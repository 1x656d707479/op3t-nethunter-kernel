import struct, sys, gzip, hashlib
# usage: verify_bootimg.py <Image.gz-dtb> <orig1> <new1> <orig2> <new2>
kimg = open(sys.argv[1], 'rb').read()
def hdr(p):
    d = open(p, 'rb').read()
    assert d[:8] == b'ANDROID!', p + ': bad magic'
    f = struct.unpack_from('<10I', d, 8)
    ks, ka, rs, ra, ss, sa, ta, pg, hv, osv = f
    name = d[48:64]; cmd = d[64:64+512]; extra = d[608:608+1024]
    off = pg
    kern = d[off:off+ks]; off += (ks + pg - 1) // pg * pg
    rd = d[off:off+rs]
    return dict(size=len(d), ks=ks, ka=ka, rs=rs, ra=ra, ss=ss, sa=sa, ta=ta, pg=pg, hv=hv, osv=osv,
                cmd=cmd.rstrip(b'\0') + extra.rstrip(b'\0'), name=name, kern=kern, rd=rd)
ok = True
for o, n in ((sys.argv[2], sys.argv[3]), (sys.argv[4], sys.argv[5])):
    a, b = hdr(o), hdr(n)
    checks = {
        'kernel == new Image.gz-dtb': b['kern'] == kimg,
        'ramdisk identical': a['rd'] == b['rd'],
        'cmdline identical': a['cmd'] == b['cmd'],
        'addrs/page/hdrver/osver identical': all(a[k] == b[k] for k in ('ka', 'ra', 'sa', 'ta', 'pg', 'hv', 'osv', 'ss')),
        'size <= 64 MiB': b['size'] <= 64 * 1024 * 1024,
    }
    print(n, b['size'], 'bytes; kernel', b['ks'], 'ramdisk', b['rs'], 'page', b['pg'], 'hdr v%d' % b['hv'])
    for k, v in checks.items():
        print('   %-36s %s' % (k, 'OK' if v else 'FAIL'))
        ok &= v
# kernel arm64 header image_size
import zlib; raw = zlib.decompressobj(31).decompress(kimg)
isz = struct.unpack_from('<Q', raw, 16)[0]
print('arm64 image_size', isz, 'limit 33030144', 'OK' if isz < 33030144 else 'TOO BIG')
ok &= isz < 33030144
v = raw.find(b'Linux version ')
print(raw[v:raw.find(b'\n', v)].decode(errors='replace'))
sys.exit(0 if ok else 1)
