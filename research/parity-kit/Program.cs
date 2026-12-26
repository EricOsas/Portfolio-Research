using System.Globalization;

if (args.Length != 2) throw new ArgumentException("Usage: Parity BARS.csv TRADES.csv");
var culture = CultureInfo.InvariantCulture;
var lines = File.ReadAllLines(args[0]);
if (lines.Length < 2 || lines[0].TrimStart('\uFEFF') != "time_utc,open,high,low,close,volume,signal")
    throw new InvalidDataException("Unexpected canonical bar header or empty input");
var rows = new List<string> { "signal_id,side,entry_utc,exit_utc,entry_model,stop,target,exit_price,exit_reason,quantity" };
DateTime previous = DateTime.MinValue;
for (int index = 1; index < lines.Length; index++)
{
    var bar = lines[index].Split(',');
    if (bar.Length != 7) throw new InvalidDataException("Expected seven bar fields");
    var time = DateTime.ParseExact(bar[0], "yyyy-MM-dd'T'HH:mm:ss'Z'", culture, DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal);
    if (time <= previous) throw new InvalidDataException("Timestamps must increase strictly");
    previous = time;
    decimal o = decimal.Parse(bar[1], culture), h = decimal.Parse(bar[2], culture), low = decimal.Parse(bar[3], culture), close = decimal.Parse(bar[4], culture), volume = decimal.Parse(bar[5], culture);
    if (low > Math.Min(o, close) || h < Math.Max(o, close) || volume < 0) throw new InvalidDataException("Invalid OHLC/volume");
    int side = int.Parse(bar[6], culture);
    if (side < -1 || side > 1) throw new InvalidDataException("Signal must be -1, 0, or 1");
    if (side == 0) continue;
    decimal stop = o - side * 2, target = o + side * 4;
    bool stopped = side == 1 ? low <= stop : h >= stop;
    bool targeted = side == 1 ? h >= target : low <= target;
    decimal price = stopped ? stop : targeted ? target : close;
    string reason = stopped ? "STOP" : targeted ? "TARGET" : "TIME";
    string Format(decimal value) => value.ToString("0.############################", culture);
    rows.Add(string.Join(",", index, side == 1 ? "LONG" : "SHORT", bar[0], bar[0], Format(o), Format(stop), Format(target), Format(price), reason, 1));
}
string output = Path.GetFullPath(args[1]);
Directory.CreateDirectory(Path.GetDirectoryName(output)!);
File.WriteAllText(output + ".tmp", string.Join("\n", rows) + "\n", new System.Text.UTF8Encoding(false));
File.Move(output + ".tmp", output, true);
Console.WriteLine($"PASS: {lines.Length - 1} bars, {rows.Count - 1} trades");
