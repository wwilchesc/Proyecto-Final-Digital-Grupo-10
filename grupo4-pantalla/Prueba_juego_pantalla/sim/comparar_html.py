"""Comparación de imágenes RGB111 de la adaptación C con el canvas del HTML."""
import pathlib, subprocess, tempfile, sys
root=pathlib.Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as tmp:
    binary=pathlib.Path(tmp)/'retrohost'
    subprocess.run(['cc','-std=c11','-O2','-Wall','-Wextra','-Werror','-I',str(root/'firmware'),str(root/'firmware/retro.c'),str(root/'sim/test_retro.c'),'-o',str(binary)],check=True)
    seq=[]
    for snake in (False,True):
        for solo in (False,True):
            seq+=['r 0']
            if snake: seq+=['i 128','i 0']
            seq+=['i 16','i 0']
            if solo: seq+=['i 128','i 0']
            seq+=['i 16','i 0']
            for j in range(40):
                if j%3==0: seq += [f'i {1<<([0,3,2,1,5,6,7,8][(j//3)%8])}','i 0']
                seq+=['t 0']
    inp=('\n'.join(seq)+'\n').encode()
    a=subprocess.check_output([str(binary)],input=inp)
    b=subprocess.check_output(['node',str(root/'sim/referencia_html.js'),str(root/'referencia/demo_consola_fpga_64x64(2).html')],input=inp)
    assert len(a)==len(b)==4096*len(seq)
    for i,cmd in enumerate(seq):
        assert a[i*4096:(i+1)*4096]==b[i*4096:(i+1)*4096],f'Diferencia en cuadro {i}: {cmd}'
    print(f'PASS: {len(seq)} cuadros RGB111 coinciden con el HTML')
# Verifica paquetes del teclado, no abre puerto ni ventana.
sys.path.insert(0,str(root))
from teclado import packet
for k,expected in [(['w'],b'\x81\xc0'),(['up'],b'\x80\xc1'),(['s','left'],b'\x84\xc8'),(['i'],b'\x80\xc1'),(['return'],b'\x90\xc0'),(['p'],b'\x80\xd0'),(['escape'],b'\x90\xd0')]:
    assert packet(k)==expected,(k,packet(k),expected)
print('PASS: paquetes de jugadores independientes')
