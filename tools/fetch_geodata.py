"""Laedt den Kartenausschnitt der U6 aus Overture Maps (S3, ohne Anmeldung) nach geodata/*.parquet.
Aufruf: fetch_geodata.py <release>   z. B. 2026-12-16.0  (Overture haelt nur die letzten Ausgaben vor)"""
import os, sys, urllib.parse
import pyarrow.compute as pc, pyarrow.dataset as ds, pyarrow.fs as fs, pyarrow.parquet as pq
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'geodata'); os.makedirs(OUT, exist_ok=True)
kw = {}
if os.environ.get('HTTPS_PROXY'):
    p = urllib.parse.urlparse(os.environ['HTTPS_PROXY']); kw['proxy_options'] = dict(scheme='http', host=p.hostname, port=p.port)
if os.environ.get('SSL_CERT_FILE'): kw['tls_ca_file_path'] = os.environ['SSL_CERT_FILE']
s3 = fs.S3FileSystem(anonymous=True, region='us-west-2', **kw)
b = lambda k: pc.field('bbox', k)
f = (b('xmin') < 9.180) & (b('xmax') > 9.050) & (b('ymin') < 48.830) & (b('ymax') > 48.785)
for th, ty in (('transportation', 'segment'), ('buildings', 'building'), ('base', 'infrastructure'), ('base', 'land_use'), ('base', 'land'), ('base', 'water')):
    t = ds.dataset(f'overturemaps-us-west-2/release/{sys.argv[1]}/theme={th}/type={ty}/', filesystem=s3, format='parquet').to_table(filter=f)
    pq.write_table(t, os.path.join(OUT, ty + '.parquet'), compression='zstd', compression_level=19); print(ty, t.num_rows)
