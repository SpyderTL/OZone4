namespace Rpi4Xr18Linux;

static class Meters
{
    public const int Count = 100;
    public const int ValueMin = -25600;
    public const int ValueMax = 0;

    static readonly int[] values = CreateValues();

    static int[] CreateValues()
    {
        int[] initial = new int[Count];
        initial.AsSpan().Fill(ValueMin);
        return initial;
    }

    public static void Update(ReadOnlySpan<int> source)
    {
        lock (values)
        {
            int n = Math.Min(source.Length, Count);
            source[..n].CopyTo(values);
            values.AsSpan(n).Fill(ValueMin);
        }
    }

    public static void CopyTo(Span<int> dest)
    {
        lock (values)
        {
            values.AsSpan(0, Math.Min(dest.Length, Count)).CopyTo(dest);
        }
    }
}
