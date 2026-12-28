"""Export and verify offline Windows and Linux archives with Godot 4.8."""
import os
from pathlib import Path
import subprocess
import zipfile

root = Path(__file__).resolve().parents[1]
engine = os.environ.get("GODOT",str(root/'.tools/godot') if (root/'.tools/godot').exists() else "godot")
project = root/'godot'
build = root/'build'
build.mkdir(exist_ok=True)


def run(command, log, cwd=project):
    with (build/log).open("w") as f:
        result = subprocess.run(command,cwd=cwd,stdout=f,stderr=subprocess.STDOUT,timeout=420)
    errors = [line for line in (build/log).read_text(errors="replace").splitlines() if 'ERROR:' in line]
    if result.returncode or errors:
        raise RuntimeError(f"See {log} (status {result.returncode}) {errors[:3]}")


def package(platform,preset,suffix):
    directory = build/platform
    directory.mkdir(exist_ok=True)
    exe = directory/('KathmanduCity'+suffix)
    pack = directory/'KathmanduCity.pck'
    print('Exporting',platform,flush=True)
    run([engine,'--headless','--export-release',preset,str(exe)],platform+'-export.log')
    assert exe.stat().st_size>10_000_000 and pack.stat().st_size>60_000_000
    # Exercise each platform's resource pack, even on a host that cannot run its binary.
    run([engine,'--headless','--main-pack',str(pack),'--fixed-fps','60','--script',
         str(root/'tests/play.gd'),'--','--test'],platform+'-test.log',directory)
    if platform=='linux' and os.name=='posix':
        run([str(exe),'--headless','--quit-after','15'],platform+'-start.log',directory)
    write_archive(platform,exe,pack)


def write_archive(platform,exe,pack):
    path = build/f'KathmanduCity-{platform}-x64.zip'
    with zipfile.ZipFile(path,'w',zipfile.ZIP_DEFLATED,compresslevel=2) as archive:
        for source in [exe,pack]:
            archive.write(source,'KathmanduCity/'+source.name)
        archive.write(root/'docs/Godot-COPYRIGHT.txt','KathmanduCity/Godot-COPYRIGHT.txt')
        archive.write(project/'fonts/OFL.txt','KathmanduCity/OFL.txt')
        guide = (root/'README.md').read_text()
        guide = guide.split('### Play from source')[0]+'### Controls'+guide.split('### Controls')[1].split('### Development')[0]+'### Credits'+guide.split('### Credits')[1]
        guide = guide.replace('docs/Godot-COPYRIGHT.txt','Godot-COPYRIGHT.txt').replace('godot/fonts/OFL.txt','OFL.txt')
        repository = 'https://github.com/milandahal1000/3d-map-final/blob/main/'
        guide = guide.replace('](screenshots/',']('+repository+'screenshots/').replace('](docs/',']('+repository+'docs/')
        archive.writestr('KathmanduCity/README.md',guide)
    with zipfile.ZipFile(path) as archive:
        assert archive.testzip() is None
    print('Verified',path,flush=True)


if __name__=='__main__':
    package('linux','Linux','.x86_64')
    package('windows','Windows Desktop','.exe')
