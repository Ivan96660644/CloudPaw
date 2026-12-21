"""Publish only the illustration catalog and its named PNG files, in an isolated checkout."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess, json, re, shutil
root=Path(__file__).resolve().parents[1]/'Album'
remote='https://github.com/Ivan96660644/CloudPaw.git'
branch='distant-mail'
with TemporaryDirectory() as tmp:
    def git(*args):
        return subprocess.check_output(['git',*args],cwd=tmp,text=True).strip()
    git('init','-q')
    git('remote','add','origin',remote)
    if git('ls-remote','--heads','origin','refs/heads/'+branch):
        git('fetch','--depth=1','origin',branch)
        git('checkout','--detach','FETCH_HEAD')
    out=Path(tmp)/'catalog.json'
    artworks=json.loads((root/'catalog.json').read_text())
    if out.exists():
        previous=json.loads(out.read_text())
        if previous!=artworks[:len(previous)]:raise ValueError('Existing catalog changed, refusing to overwrite it')
    ids=set()
    for art in artworks:
        key=art['id']
        if not re.fullmatch('[a-z0-9-]{1,48}',key) or key in ids or set(art)!={'id','title','note','themes'}:raise ValueError(key)
        ids.add(key)
        image=root/(key+'.png')
        if image.is_symlink() or image.read_bytes()[:8]!=b'\x89PNG\r\n\x1a\n':raise ValueError(key)
        dest=Path(tmp)/image.name
        if dest.exists() and dest.read_bytes()!=image.read_bytes():raise ValueError('Old image changed')
        shutil.copyfile(image,dest)
        git('add','--',image.name)
    out.write_text(json.dumps(artworks,ensure_ascii=False,indent=2)+'\n')
    git('add','--','catalog.json')
    if git('diff','--cached','--name-only'):
        git('-c','user.name=CloudPaw','-c','user.email=cloudpaw@users.noreply.github.com','commit','-qm','Illustrated letters')
        git('push','origin','HEAD:refs/heads/'+branch)
    print(len(ids),'letters',git('rev-parse','HEAD'))
