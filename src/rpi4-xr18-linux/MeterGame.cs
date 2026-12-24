using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;
using Microsoft.Xna.Framework.Input;
using Rpi4Xr18Linux.Visualizations;
using System.Runtime.InteropServices;

namespace Rpi4Xr18Linux;

sealed class MeterGame : Game
{
    const int ScreenW = 1280;
    const int ScreenH = 720;
    const float FadeOutSeconds = 0.35f;
    const float FadeInSeconds = 0.40f;

    enum FadeState
    {
        None,
        Out,
        In,
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Rectangle fadeRect = new(0, 0, ScreenW, ScreenH);

    readonly GraphicsDeviceManager graphics;
    readonly Xr18Client client = new();
    readonly int[] meters = new int[Meters.Count];
    readonly IVisualization[] visualizations =
    {
        new BarsVisualization(),
        new DragonVisualization(),
        new StormVisualization(),
        new CampfireVisualization(),
        new HauntedHouseVisualization(),
        new DeepSeaVisualization(),
        new SpaceVisualization(),
        new GhostTrainVisualization(),
        new SkeletonBandVisualization(),
        new AmpWallVisualization(),
        new PyroVisualization(),
        new LaserVisualization(),
        new CrowdVisualization(),
        new GearsVisualization(),
        new BlindersVisualization(),
        new AnvilVisualization(),
        new PartyDragonVisualization(),
        new LogoVisualization(),
        new NeonCityVisualization(),
        new VolcanoVisualization(),
        new SamuraiVisualization(),
        new GrungeGarageVisualization(),
        new MetalStageVisualization(),
        new GrungeRainVisualization(),
        new DemonVisualization(),
        new GhoulVisualization(),
        new CloudVisualization(),
    };
    IVisualization visualization;
    SpriteBatch? fadeBatch;
    Texture2D? fadePixel;
    KeyboardState previousKeys;
    FadeState fadeState;
    float fadeAlpha;
    int pendingVisualization = -1;
    double nextSendSeconds;
    double sendInterval;

    public MeterGame()
    {
        visualization = visualizations[0];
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
        // The Linux SDL library name is not used on Windows.
        if (!OperatingSystem.IsWindows())
            SDL_SetWindowSize(Window.Handle, ScreenW, ScreenH);
        for (int i = 0; i < visualizations.Length; i++)
            visualizations[i].LoadContent(GraphicsDevice);
        fadeBatch = new SpriteBatch(GraphicsDevice);
        fadePixel = new Texture2D(GraphicsDevice, 1, 1);
        fadePixel.SetData(WhitePixelData);
    }

    protected override void Update(GameTime gameTime)
    {
        client.Poll();
        Meters.CopyTo(meters);

        KeyboardState keys = Keyboard.GetState();
        int requested = -1;
        if (IsNewPress(keys, Keys.D1) || IsNewPress(keys, Keys.NumPad1))
            requested = 0;
        if (IsNewPress(keys, Keys.D2) || IsNewPress(keys, Keys.NumPad2))
            requested = 1;
        if (IsNewPress(keys, Keys.D3) || IsNewPress(keys, Keys.NumPad3))
            requested = 2;
        if (IsNewPress(keys, Keys.D4) || IsNewPress(keys, Keys.NumPad4))
            requested = 3;
        if (IsNewPress(keys, Keys.D5) || IsNewPress(keys, Keys.NumPad5))
            requested = 4;
        if (IsNewPress(keys, Keys.D6) || IsNewPress(keys, Keys.NumPad6))
            requested = 5;
        if (IsNewPress(keys, Keys.D7) || IsNewPress(keys, Keys.NumPad7))
            requested = 6;
        if (IsNewPress(keys, Keys.D8) || IsNewPress(keys, Keys.NumPad8))
            requested = 7;
        if (IsNewPress(keys, Keys.D9) || IsNewPress(keys, Keys.NumPad9))
            requested = 8;
        if (IsNewPress(keys, Keys.D0) || IsNewPress(keys, Keys.NumPad0))
            requested = 9;
        if (IsNewPress(keys, Keys.A))
            requested = 10;
        if (IsNewPress(keys, Keys.B))
            requested = 11;
        if (IsNewPress(keys, Keys.C))
            requested = 12;
        if (IsNewPress(keys, Keys.D))
            requested = 13;
        if (IsNewPress(keys, Keys.E))
            requested = 14;
        if (IsNewPress(keys, Keys.F))
            requested = 15;
        if (IsNewPress(keys, Keys.G))
            requested = 16;
        if (IsNewPress(keys, Keys.H))
            requested = 17;
        if (IsNewPress(keys, Keys.I))
            requested = 18;
        if (IsNewPress(keys, Keys.J))
            requested = 19;
        if (IsNewPress(keys, Keys.K))
            requested = 20;
        if (IsNewPress(keys, Keys.L))
            requested = 21;
        if (IsNewPress(keys, Keys.M))
            requested = 22;
        if (IsNewPress(keys, Keys.N))
            requested = 23;
        if (IsNewPress(keys, Keys.O))
            requested = 24;
        if (IsNewPress(keys, Keys.P))
            requested = 25;
        if (IsNewPress(keys, Keys.Q))
            requested = 26;
        previousKeys = keys;
        if (requested >= 0 && fadeState == FadeState.None && visualizations[requested] != visualization)
        {
            pendingVisualization = requested;
            fadeState = FadeState.Out;
            fadeAlpha = 0f;
        }

        UpdateFade((float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1));
        visualization.Update(gameTime, meters);

        double now = gameTime.TotalGameTime.TotalSeconds;
        if (now >= nextSendSeconds)
        {
            client.SendRequests();
            nextSendSeconds = now + sendInterval;
        }
        base.Update(gameTime);
    }

    bool IsNewPress(KeyboardState keys, Keys key)
    {
        return keys.IsKeyDown(key) && !previousKeys.IsKeyDown(key);
    }

    void UpdateFade(float dt)
    {
        if (fadeState == FadeState.Out)
        {
            fadeAlpha += dt / FadeOutSeconds;
            if (fadeAlpha >= 1f)
            {
                fadeAlpha = 1f;
                visualization = visualizations[pendingVisualization];
                pendingVisualization = -1;
                fadeState = FadeState.In;
            }
        }
        else if (fadeState == FadeState.In)
        {
            fadeAlpha -= dt / FadeInSeconds;
            if (fadeAlpha <= 0f)
            {
                fadeAlpha = 0f;
                fadeState = FadeState.None;
            }
        }
    }

    protected override void Draw(GameTime gameTime)
    {
        visualization.Draw(GraphicsDevice, meters);
        if (fadeAlpha > 0f)
        {
            byte alpha = (byte)(Math.Clamp(fadeAlpha, 0f, 1f) * 255f);
            fadeBatch!.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend);
            fadeBatch.Draw(fadePixel, fadeRect, new Color((byte)0, (byte)0, (byte)0, alpha));
            fadeBatch.End();
        }
        base.Draw(gameTime);
    }

    protected override void UnloadContent()
    {
        fadePixel?.Dispose();
        fadeBatch?.Dispose();
        for (int i = 0; i < visualizations.Length; i++)
            visualizations[i].Dispose();
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
            client.Dispose();
        base.Dispose(disposing);
    }
}
