#!/usr/bin/env python3
"""Dump macOS keyboard layout mappings via Carbon UCKeyTranslate.

Prints, for each physical ANSI key, the character it produces in a given
layout at shift level 0 and 1. Used to build layout .map files.
"""
import ctypes
import sys
from ctypes import (POINTER, byref, c_bool, c_char_p, c_long, c_uint8,
                    c_uint16, c_uint32, c_ulong, c_void_p, create_string_buffer)

try:
    Carbon = ctypes.CDLL('/System/Library/Frameworks/Carbon.framework/Carbon')
except OSError:
    sys.exit('macOS only: this tool reads keyboard layouts via the Carbon '
             'framework; on other systems write the .map file by hand')

Carbon.TISCreateInputSourceList.restype = c_void_p
Carbon.TISCreateInputSourceList.argtypes = [c_void_p, c_bool]
Carbon.TISGetInputSourceProperty.restype = c_void_p
Carbon.TISGetInputSourceProperty.argtypes = [c_void_p, c_void_p]
Carbon.CFArrayGetCount.restype = c_long
Carbon.CFArrayGetCount.argtypes = [c_void_p]
Carbon.CFArrayGetValueAtIndex.restype = c_void_p
Carbon.CFArrayGetValueAtIndex.argtypes = [c_void_p, c_long]
Carbon.CFStringGetCString.restype = c_bool
Carbon.CFStringGetCString.argtypes = [c_void_p, c_char_p, c_long, c_uint32]
Carbon.CFDataGetBytePtr.restype = c_void_p
Carbon.CFDataGetBytePtr.argtypes = [c_void_p]
Carbon.UCKeyTranslate.restype = c_long
Carbon.UCKeyTranslate.argtypes = [
    c_void_p, c_uint16, c_uint16, c_uint32, c_uint32, c_uint32,
    POINTER(c_uint32), c_ulong, POINTER(c_ulong), POINTER(c_uint16)]
Carbon.LMGetKbdType.restype = c_uint8
Carbon.LMGetKbdType.argtypes = []

kTISPropertyInputSourceID = c_void_p.in_dll(Carbon, 'kTISPropertyInputSourceID')
kTISPropertyUnicodeKeyLayoutData = c_void_p.in_dll(Carbon, 'kTISPropertyUnicodeKeyLayoutData')
kCFStringEncodingUTF8 = 0x08000100
# UCKeyTranslate output depends on the physical keyboard type: e.g. RussianWin
# maps the backtick key to ё on ANSI (40) but to ] on ISO machines. Pin ANSI
# for reproducible maps; --kbd-type overrides (see LMGetKbdType for "native").
KBD_TYPE = 40

# ANSI virtual keycodes for keys that differ across layouts (letters + punct)
ANSI_KEYCODES = [
    50, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24,   # ` 1..0 - =
    12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30, 42,   # qwertyuiop [ ] \
    0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39,                 # asdfghjkl ; '
    6, 7, 8, 9, 11, 45, 46, 43, 47, 44,                    # zxcvbnm , . /
]


def cfstr(cfs):
    buf = create_string_buffer(512)
    Carbon.CFStringGetCString(cfs, buf, 512, kCFStringEncodingUTF8)
    return buf.value.decode()


def list_sources():
    lst = Carbon.TISCreateInputSourceList(None, True)
    return [Carbon.CFArrayGetValueAtIndex(lst, i)
            for i in range(Carbon.CFArrayGetCount(lst))]


def source_id(src):
    sid = Carbon.TISGetInputSourceProperty(src, kTISPropertyInputSourceID)
    return cfstr(sid) if sid else None


def layout_ptr(src):
    data = Carbon.TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData)
    if not data:
        return None
    return Carbon.CFDataGetBytePtr(data)


def translate(lp, keycode, shift):
    dead = c_uint32(0)
    length = c_ulong(0)
    chars = (c_uint16 * 8)()
    mod = 2 if shift else 0  # (shiftKey=0x0200) >> 8
    err = Carbon.UCKeyTranslate(lp, keycode, 0, mod, KBD_TYPE, 1,
                                byref(dead), 8, byref(length), chars)
    if err != 0:
        return '<err>'
    return ''.join(chr(c) for c in chars[:length.value])


USAGE = '''usage:
  dump_layout.py --list                    list input source IDs
  dump_layout.py <base> <target>           5-column dump for eyeball verification
  dump_layout.py --map <base> <target>     ready layouts/*.map file on stdout

Short names expand to com.apple.keylayout.<name>, e.g. ABC, RussianWin.
--kbd-type <n>|native selects the keyboard type (default 40, ANSI); layouts
map corner keys differently per keyboard type, "native" uses this machine's.'''


def expand_id(name):
    return name if '.' in name else 'com.apple.keylayout.' + name


def find_layouts(base_id, target_id):
    base = target = None
    for src in list_sources():
        sid = source_id(src)
        if sid == base_id:
            base = layout_ptr(src)
        if sid == target_id:
            target = layout_ptr(src)
    for ptr, sid in ((base, base_id), (target, target_id)):
        if not ptr:
            sys.exit(f'layout not found: {sid} (see --list)')
    return base, target


def emit_map(base, target, base_id, target_id):
    print(f'## {target_id} vs {base_id}, keyboard type {KBD_TYPE} (40 = ANSI).')
    print('## Generated with tools/dump_layout.py --map. Format: '
          '<base-char><TAB><target-char>, identity pairs omitted.')
    print('## Comment lines start with "##". A line starting with a single '
          '"#" is data.')
    for kc in ANSI_KEYCODES:
        for shift in (0, 1):
            us = translate(base, kc, shift)
            ru = translate(target, kc, shift)
            # skip dead keys / multi-char output: not bindable as tmux keys
            if len(us) != 1 or len(ru) != 1 or us == ru:
                continue
            print(f'{us}\t{ru}')


def main():
    global KBD_TYPE
    args = sys.argv[1:]
    if '--kbd-type' in args:
        i = args.index('--kbd-type')
        if i + 1 >= len(args):
            sys.exit(USAGE)
        val = args[i + 1]
        KBD_TYPE = Carbon.LMGetKbdType() if val == 'native' else int(val)
        del args[i:i + 2]
    if args == ['--list']:
        for src in list_sources():
            sid = source_id(src)
            if sid and layout_ptr(src):
                print(sid)
        return

    as_map = bool(args) and args[0] == '--map'
    if as_map:
        args = args[1:]
    if len(args) != 2:
        sys.exit(USAGE)

    base_id, target_id = expand_id(args[0]), expand_id(args[1])
    base, target = find_layouts(base_id, target_id)

    if as_map:
        emit_map(base, target, base_id, target_id)
        return

    for kc in ANSI_KEYCODES:
        row = [translate(base, kc, 0), translate(base, kc, 1),
               translate(target, kc, 0), translate(target, kc, 1)]
        print(f'{kc}\t' + '\t'.join(row))


if __name__ == '__main__':
    main()
