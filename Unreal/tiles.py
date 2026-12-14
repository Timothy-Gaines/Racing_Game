from pathlib import Path
import json
folder=Path(__file__).parent/'Exchange'
totals={}
with (folder/'Mesa.bin').open('rb') as f:
    while line:=f.readline():
        key,n,m,b=json.loads(line)
        part='Shrub' if key=='Solid_ffffff_0_86' else 'Ridge' if key.startswith('sandstone') else 'Road'
        total=totals.get(part,0)
        name=part+str(total//350000)
        data=f.read(n*12+m*4)
        with (folder/(name+'.bin')).open('wb' if name not in totals else 'ab') as target:
            target.write(line+data)
        totals[part]=total+n
        totals[name]=1

