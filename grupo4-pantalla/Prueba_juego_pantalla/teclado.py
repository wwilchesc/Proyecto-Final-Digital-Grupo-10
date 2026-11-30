#!/usr/bin/env python3
"""Teclado USB-UART para la FPGA. No ejecuta el juego ni envía imágenes."""
import argparse
import os
import termios
import tkinter as tk

# bit 0 arriba, 1 derecha, 2 abajo, 3 izquierda, 4 botón.
GROUPS = ({'w':1,'d':2,'s':4,'a':8,'return':16,'kp_enter':16,'space':16,'escape':16},
          {'up':1,'right':2,'down':4,'left':8,'i':1,'l':2,'k':4,'j':8,'p':16,'escape':16})

def packet(keys):
    masks=[]
    for mapping in GROUPS:
        direction=0; button=0
        # La última dirección presionada tiene prioridad, sin diagonales.
        for key in keys:
            bit=mapping.get(key,0)
            if bit==16: button=16
            elif bit: direction=bit
        masks.append(direction|button)
    return bytes((0x80|masks[0],0xc0|masks[1]))

def open_serial(port):
    fd=os.open(port,os.O_RDWR|os.O_NOCTTY|os.O_NONBLOCK)
    try:
        a=termios.tcgetattr(fd)
        a[0]=0; a[1]=0; a[2]=termios.CS8|termios.CLOCAL|termios.CREAD; a[3]=0
        a[4]=termios.B115200; a[5]=termios.B115200
        a[6][termios.VMIN]=0; a[6][termios.VTIME]=0
        termios.tcsetattr(fd,termios.TCSANOW,a)
        return fd
    except BaseException:
        os.close(fd); raise

def main():
    p=argparse.ArgumentParser(); p.add_argument('--port',default='/dev/ttyUSB1'); args=p.parse_args()
    try: fd=open_serial(args.port)
    except OSError as e: p.exit(1,f'No se puede abrir {args.port}: {e}\n')
    try: root=tk.Tk()
    except BaseException: os.close(fd); raise
    root.title('Control de consola FPGA — UART'); root.geometry('620x340')
    pressed={}; pending={}; alive=True
    status=tk.StringVar(value=f'Puerto {args.port} · 115200 8N1')
    tk.Label(root,text='CONTROL DE LA FPGA',font=('Sans',18,'bold')).pack(pady=14)
    tk.Label(root,text='Jugador 1: WASD · Jugador 2: flechas (o IJKL)\nEnter o espacio: confirmar / continuar / repetir\nP: pausa · Esc: pausa; otra vez, menú\nEn el menú: dirección cambia opción; Enter confirma',justify='left',font=('Sans',12)).pack(pady=12)
    tk.Label(root,text='Mantén esta ventana enfocada. Mira el juego en el panel LED.',wraplength=560).pack(pady=8)
    tk.Label(root,textvariable=status).pack(pady=8)
    def send():
        if not alive: return
        data=packet(pressed)
        try:
            n=os.write(fd,data)
            if n!=len(data): status.set('Puerto ocupado; reintentando en el próximo envío')
            else: status.set(f'{args.port} · J1={data[0]&31:05b} · J2={data[1]&31:05b}')
        except BlockingIOError: status.set('Puerto ocupado; reintentando')
        except OSError as e: status.set(f'Error de UART: {e}')
    def down(e):
        key=e.keysym.lower()
        if key not in GROUPS[0] and key not in GROUPS[1]: return
        if key in pending: root.after_cancel(pending.pop(key))
        if key not in pressed: pressed[key]=True; send()
        return 'break'
    def up(e):
        key=e.keysym.lower()
        if key not in pressed: return
        def release():
            pending.pop(key,None); pressed.pop(key,None); send()
        if key in pending: root.after_cancel(pending.pop(key))
        # Linux/X11 puede producir release+press por repetición automática.
        pending[key]=root.after(12,release)
        return 'break'
    def neutral(e=None):
        for job in pending.values(): root.after_cancel(job)
        pending.clear(); pressed.clear(); send()
    def heartbeat():
        if alive: send(); root.after(20,heartbeat)
    def close():
        nonlocal alive
        neutral(); alive=False; os.close(fd); root.destroy()
    root.bind('<KeyPress>',down); root.bind('<KeyRelease>',up)
    root.bind('<FocusOut>',neutral); root.protocol('WM_DELETE_WINDOW',close)
    root.focus_set(); heartbeat(); root.mainloop()

if __name__=='__main__': main()
