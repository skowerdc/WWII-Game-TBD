"""Sets the Godot import options of the model textures: mipmaps, VRAM compression, normal maps. Run after the first import, then import again."""
import glob, os, re
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..'))
for d in ('soldiers', 'weapons', 'gibs'):
	for f in glob.glob(ROOT + '/assets/%s/*.png.import' % d):
		s = o = open(f).read(); n = '_normal' in f
		for k, v in (('compress/mode', 2), ('compress/high_quality', 'true' if '_albedo' in f else 'false'), ('compress/normal_map', 1 if n else 2), ('mipmaps/generate', 'true'), ('detect_3d/compress_to', 0)): s = re.sub(r'(?m)^%s=.*$' % re.escape(k), '%s=%s' % (k, v), s)
		if s != o: open(f + '.tmp', 'w').write(s); os.replace(f + '.tmp', f)
