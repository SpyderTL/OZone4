namespace Rpi4Xr18Linux;

static class Program
{
    static void Main(string[] args)
    {
        using var game = new MeterGame();
        game.Run();
    }
}
