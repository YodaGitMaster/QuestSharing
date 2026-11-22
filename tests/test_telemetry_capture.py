"""Actual Lua packets rasterized at display offsets/scales/colors, plus GDI cleanup mocks."""
import ctypes
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "companion"))
from navigate import Windows, decode_colors
from telemetry import Image, locate_strip
from test_windows_navigation import telemetry_game


def colors():
    raw=telemetry_game().eval("NS.betaTelemetry.packet()")
    return [tuple(raw[i][j] for j in range(1,4)) for i in range(1,len(raw)+1)]


def raster(values, x=21, y=17, size=8, shift=False, width=None, height=90):
    width=width or math.ceil(x+len(values)*size+8)
    data=bytearray(width*height*4)
    for i,color in enumerate(values):
        if shift:color=tuple(18 if v<128 else 238 for v in color)
        r,g,b=color
        for py in range(y,min(height,y+round(size))):
            for px in range(x+math.floor(i*size),min(width,x+math.floor((i+1)*size))):
                p=(py*width+px)*4;data[p:p+4]=bytes((b,g,r,255))
    return Image(width,height,bytes(data))


def test_actual_lua_v2_packet_is_found_at_offsets_and_display_scales():
    values=colors()
    assert len(values)==30 and decode_colors(values).protocol==2
    for x,y,size in ((8,8,8),(21,17,8),(9,13,12),(13,11,4),(32,25,16),(8,8,24)):
        image=raster(values,x,y,size)
        packet,hint=locate_strip(image)
        assert packet and packet.protocol==2 and packet.distance==20,(x,y,size)
        assert (hint.x,hint.y)==(x,y)


def test_fractional_cell_sizes_and_color_changes_remain_decodable():
    for size in (5.75,7.5,8.25,11.5):
        packet,hint=locate_strip(raster(colors(),size=size,shift=True))
        assert packet and packet.flags&1 and abs(packet.error)<.0001,size


def test_cached_strip_loss_returns_none_before_full_search_reacquires():
    reader=Windows.__new__(Windows)
    reader.strip_hint=reader.capture_geometry=None
    reader.capture_status=""
    image=raster(colors())
    reader.capture=lambda hwnd:image
    assert reader.read(42)
    first=reader.strip_hint
    image=raster(colors(),x=73,y=27)
    assert reader.read(42) is None, "stop policy gets a missing frame before any new search"
    assert reader.strip_hint is None
    assert reader.read(42)
    assert reader.strip_hint.x==73 and reader.strip_hint!=first
    assert "v2" in reader.capture_status


def test_bad_crc_partial_strip_and_unrelated_image_are_rejected():
    values=colors();values[12]=tuple(255-v for v in values[12])
    assert locate_strip(raster(values))[0] is None
    assert locate_strip(raster(colors(),width=100))[0] is None
    assert locate_strip(Image(160,80,bytes(160*80*4)))[0] is None


def test_legacy_v1_packet_still_reads_when_shifted_or_scaled():
    data=[1,5,0,1,0,128,200,0]
    checksum=0
    for value in data:checksum^=value
    values=[(33,212,99),(221,51,173),tuple(data[:3]),tuple(data[3:6]),tuple(data[6:]+[checksum])]
    packet,hint=locate_strip(raster(values,x=31,y=11,size=12))
    assert packet and packet.protocol==1 and packet.sequence==5 and packet.distance==20


class WinTypes:
    DWORD=ctypes.c_uint32
    LONG=ctypes.c_int32
    WORD=ctypes.c_uint16
    class POINT(ctypes.Structure):_fields_=[('x',ctypes.c_int32),('y',ctypes.c_int32)]
    class RECT(ctypes.Structure):_fields_=[('left',ctypes.c_int32),('top',ctypes.c_int32),('right',ctypes.c_int32),('bottom',ctypes.c_int32)]


class ScreenAPI:
    def __init__(self):self.released=[]
    def ClientToScreen(self,hwnd,p):p._obj.x,p._obj.y=100,120;return 1
    def GetClientRect(self,hwnd,p):p._obj.right,p._obj.bottom=320,90;return 1
    def GetDC(self,hwnd):return 11
    def ReleaseDC(self,hwnd,dc):self.released.append(dc);return 1


class GDI:
    def __init__(self,image,fail=None):
        self.image,self.fail=image,fail
        self.selected=14;self.deleted=[];self.contexts=[];self.copy_args=None
    def CreateCompatibleDC(self,dc):return 0 if self.fail=='dc' else 12
    def CreateCompatibleBitmap(self,dc,w,h):return 0 if self.fail=='bitmap' else 13
    def SelectObject(self,dc,obj):
        if self.fail=='select' and obj==13:return 0
        old,self.selected=self.selected,obj;return old
    def BitBlt(self,*args):self.copy_args=args;return 0 if self.fail=='copy' else 1
    def GetDIBits(self,dc,bitmap,start,height,buffer,info,usage):
        assert self.selected!=bitmap, "bitmap must be deselected before GetDIBits"
        assert info._obj.header.size==40 and info._obj.header.height==-90
        if self.fail=='read':return 0
        ctypes.memmove(buffer,self.image.bgra,len(self.image.bgra));return height
    def DeleteObject(self,obj):self.deleted.append(obj);return 1
    def DeleteDC(self,dc):self.contexts.append(dc);return 1


def reader(fail=None):
    w=Windows.__new__(Windows);w.ct=ctypes;w.wt=WinTypes
    w.user=ScreenAPI();w.gdi=GDI(raster(colors(),width=320,height=90),fail)
    w.strip_hint=w.capture_geometry=None;w.capture_status=""
    return w


def test_atomic_windows_capture_uses_client_origin_and_releases_all_handles():
    w=reader();image=w.capture(42)
    assert locate_strip(image)[0]
    assert w.gdi.copy_args[6:8]==(100,120)
    assert w.user.released==[11] and w.gdi.deleted==[13] and w.gdi.contexts==[12]


def test_window_geometry_change_returns_missing_frame_before_reacquiring():
    w=reader()
    assert w.read(42)
    def moved(hwnd, point):
        point._obj.x,point._obj.y=200,220
        return 1
    w.user.ClientToScreen=moved
    assert w.read(42) is None and w.strip_hint is None
    assert "moved/resized" in w.capture_status
    assert w.read(42)


def test_capture_failures_release_partial_resources_and_explain_failure():
    for stage in ('dc','bitmap','select','copy','read'):
        w=reader(stage)
        assert w.read(42) is None and w.capture_status.startswith("Screen capture error:")
        assert w.user.released==[11]
        if stage!='dc':assert w.gdi.contexts==[12]
        if stage!='bitmap':assert w.gdi.deleted==[13]


if __name__=='__main__':
    failed=0
    for name,fn in sorted(list(globals().items())):
        if name.startswith('test_') and callable(fn):
            try:fn();print('ok',name)
            except Exception as e:failed+=1;print('FAIL',name,repr(e))
    sys.exit(bool(failed))
