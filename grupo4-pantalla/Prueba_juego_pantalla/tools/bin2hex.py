import sys
from pathlib import Path
raw=Path(sys.argv[1]).read_bytes()
if len(raw)>32768: sys.exit('ERROR: firmware supera 32 KiB')
raw=raw.ljust(32768,b'\0')
Path(sys.argv[2]).write_text(''.join(f'{int.from_bytes(raw[i:i+4],"little"):08x}\n' for i in range(0,32768,4)))
