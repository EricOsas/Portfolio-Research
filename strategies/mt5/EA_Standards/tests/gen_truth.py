# Generates dst_truth.txt (IANA tzdata, every UTC hour 2007-2035) used by core_test.cpp. Needs Python 3.9+ with tzdata.
import datetime as dt
from zoneinfo import ZoneInfo
ny=ZoneInfo("America/New_York"); be=ZoneInfo("Europe/Berlin")
t=dt.datetime(2007,1,1,tzinfo=dt.timezone.utc); end=dt.datetime(2036,1,1,tzinfo=dt.timezone.utc)
with open("dst_truth.txt","w") as o:
    while t<end:
        o.write(f"{int(t.timestamp())} {int(t.astimezone(ny).utcoffset().total_seconds())} {int(t.astimezone(be).utcoffset().total_seconds())-3600}\n"); t+=dt.timedelta(hours=1)
