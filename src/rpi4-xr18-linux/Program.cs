using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;

namespace Rpi4Xr18Linux;

static class Program
{
    static void Main(string[] args)
    {
        using var game = new MeterGame();
        game.Run();
    }
}

// X-AIR OSC client: sends /xinfo and /meters/4 requests and stores 100 meter values.
sealed class Xr18Client : IDisposable
{
    public const int OscPort = 10024;
    const int ValueMin = -25600;
    const int ValueMax = 0;

    readonly UdpClient udp;
    readonly IPEndPoint mixer;
    readonly int[] meters = new int[100];
    volatile bool meterDataSeen;

    public Xr18Client()
    {
        string ip = Environment.GetEnvironmentVariable("XR_MIXER_IP") ?? "192.168.0.2";
        mixer = new IPEndPoint(IPAddress.Parse(ip), OscPort);
        udp = new UdpClient();
        udp.Client.Bind(new IPEndPoint(IPAddress.Any, OscPort));
        udp.Client.ReceiveTimeout = 0;
    }

    public bool MeterDataSeen => meterDataSeen;

    public void CopyMeters(Span<int> dest)
    {
        lock (meters)
        {
            meters.CopyTo(dest);
        }
    }

    public void SendRequests()
    {
        SendOsc("/xinfo\0\0"u8.ToArray());
        SendOsc("/meters\0,s\0\0/meters/4\0\0\0"u8.ToArray());
    }

    void SendOsc(byte[] payload)
    {
        try
        {
            udp.Send(payload, payload.Length, mixer);
        }
        catch (SocketException)
        {
        }
    }

    public void Poll()
    {
        while (udp.Available > 0)
        {
            IPEndPoint remote = new(IPAddress.Any, 0);
            byte[] data;
            try
            {
                data = udp.Receive(ref remote);
            }
            catch (SocketException)
            {
                break;
            }
            HandlePacket(data, remote);
        }
    }

    void HandlePacket(byte[] data, IPEndPoint remote)
    {
        if (data.Length >= 8 && data.AsSpan(0, 6).SequenceEqual("/xinfo"u8))
        {
            return;
        }
        if (data.Length < 24)
            return;
        if (data[0] != (byte)'/' || data[1] != (byte)'m' || data[7] != (byte)'/' || data[8] != (byte)'4')
            return;
        if (data[12] != (byte)',' || data[13] != (byte)'b')
            return;

        int blobSize = (data[16] << 24) | (data[17] << 16) | (data[18] << 8) | data[19];
        if (blobSize < 8)
            return;
        int blob = 20;
        int count = data[blob] | (data[blob + 1] << 8) | (data[blob + 2] << 16) | (data[blob + 3] << 24);
        if (count <= 0)
            return;

        int available = Math.Min((data.Length - blob - 4) / 2, (blobSize - 4) / 2);
        int n = Math.Min(Math.Min(count, 100), available);
        if (n <= 0)
            return;

        lock (meters)
        {
            for (int i = 0; i < n; i++)
            {
                short v = (short)(data[blob + 4 + i * 2] | (data[blob + 4 + i * 2 + 1] << 8));
                meters[i] = Math.Clamp((int)v, ValueMin, ValueMax);
            }
            for (int i = n; i < 100; i++)
                meters[i] = 0;
        }
        meterDataSeen = true;
    }

    public void Dispose() => udp.Dispose();
}

sealed class MeterGame : Game
{
    const int ScreenW = 1280;
    const int ScreenH = 720;

    const int BarLeft = 30;
    const int BarTop = 20;
    const int BarW = 10;
    const int BarPitch = 12;
    const int PlotH = 680;
    const int PlotBottom = 700;

    static readonly Color BackColor = new(0x10, 0x18, 0x20);
    static readonly Color RedColor = new(0xFF, 0x30, 0x20);
    static readonly Color YellowColor = new(0xFF, 0xD0, 0x20);
    static readonly Color GreenColor = new(0x20, 0xD0, 0x40);

    readonly GraphicsDeviceManager graphics;
    readonly Xr18Client client = new();
    readonly int[] meters = new int[100];
    SpriteBatch? spriteBatch;
    Texture2D? pixel;
    double nextSendSeconds;
    double sendInterval;

    public MeterGame()
    {
        graphics = new GraphicsDeviceManager(this)
        {
            PreferredBackBufferWidth = ScreenW,
            PreferredBackBufferHeight = ScreenH,
            SynchronizeWithVerticalRetrace = true,
        };
        IsFixedTimeStep = true;
        TargetElapsedTime = TimeSpan.FromTicks(166670);
        Window.AllowUserResizing = false;
        Window.Title = "OZone4 XR18 Meters";
        IsMouseVisible = false;
        sendInterval = 8.0;
    }

    protected override void Initialize()
    {
        base.Initialize();
        // Send the first request at startup, then every 8 seconds.
        nextSendSeconds = 0;
    }

    [DllImport("libSDL2-2.0.so.0", CallingConvention = CallingConvention.Cdecl)]
    static extern void SDL_SetWindowSize(IntPtr window, int w, int h);

    protected override void LoadContent()
    {
        // MonoGame creates the SDL window at 800x600 first. Resize it so KMS/DRM
        // selects the 1280x720 display mode instead of an 800x600 mode.
        SDL_SetWindowSize(Window.Handle, ScreenW, ScreenH);
        spriteBatch = new SpriteBatch(GraphicsDevice);
        pixel = new Texture2D(GraphicsDevice, 1, 1);
        pixel.SetData(new[] { Color.White });
    }

    protected override void Update(GameTime gameTime)
    {
        client.Poll();

        double now = gameTime.TotalGameTime.TotalSeconds;
        if (now >= nextSendSeconds)
        {
            client.SendRequests();
            nextSendSeconds = now + sendInterval;
        }
        base.Update(gameTime);
    }

    protected override void Draw(GameTime gameTime)
    {
        GraphicsDevice.Clear(BackColor);
        client.CopyMeters(meters);

        spriteBatch!.Begin(SpriteSortMode.Deferred, BlendState.Opaque, SamplerState.PointClamp);
        for (int i = 0; i < 100; i++)
        {
            // height = (raw + 25600) * 680 / 25600, floor -100 dB, top 0 dB.
            int h = (meters[i] + 25600) * PlotH / 25600;
            h = Math.Clamp(h, 0, PlotH);
            if (h == 0)
                continue;

            int x = BarLeft + i * BarPitch;
            int y0 = PlotBottom - h;

            // Red region: rows 20..88.
            DrawRegion(x, y0, BarTop, 88, RedColor);
            // Yellow region: rows 88..190.
            DrawRegion(x, y0, 88, 190, YellowColor);
            // Green region: rows 190..700.
            DrawRegion(x, y0, 190, PlotBottom, GreenColor);
        }
        spriteBatch.End();

        base.Draw(gameTime);
    }

    void DrawRegion(int x, int barTop, int regionTop, int regionBottom, Color color)
    {
        int top = Math.Max(barTop, regionTop);
        int bottom = Math.Min(PlotBottom, regionBottom);
        if (bottom <= top)
            return;
        spriteBatch!.Draw(pixel, new Rectangle(x, top, BarW, bottom - top), color);
    }

    protected override void UnloadContent()
    {
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
            client.Dispose();
        base.Dispose(disposing);
    }
}
