using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key D: industrial gears turning in front of a furnace glow. Loudness speeds them up.
sealed class GearsVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int GearCount = 6;
    const int SteamCount = 40;

    struct Gear
    {
        public Vector2 Pos;
        public float Radius;
        public float Teeth;
        public float Speed;
        public float Angle;
    }

    struct Steam
    {
        public bool Active;
        public Vector2 Pos;
        public Vector2 Vel;
        public float Age;
        public float Life;
        public float Size;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Gear[] gears = new Gear[GearCount];
    readonly Steam[] steam = new Steam[SteamCount];
    readonly Random random = new(9090);
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? disc;
    Texture2D? pixel;
    float elapsedSeconds;
    float puffTimer;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        disc = SceneUtil.Load(graphicsDevice, "disc.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        gears[0] = new Gear { Pos = new Vector2(230f, 320f), Radius = 185f, Teeth = 14f, Speed = 0.35f };
        gears[1] = new Gear { Pos = new Vector2(545f, 505f), Radius = 125f, Teeth = 10f, Speed = -0.51f };
        gears[2] = new Gear { Pos = new Vector2(860f, 270f), Radius = 155f, Teeth = 12f, Speed = 0.41f };
        gears[3] = new Gear { Pos = new Vector2(1120f, 520f), Radius = 105f, Teeth = 9f, Speed = -0.58f };
        gears[4] = new Gear { Pos = new Vector2(640f, 150f), Radius = 88f, Teeth = 8f, Speed = -0.72f };
        gears[5] = new Gear { Pos = new Vector2(40f, 640f), Radius = 110f, Teeth = 10f, Speed = 0.55f };
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        float rate = 0.35f + 1.4f * loudAmount;
        for (int i = 0; i < GearCount; i++)
            gears[i].Angle += gears[i].Speed * rate * dt;

        puffTimer -= dt;
        if (puffTimer <= 0f)
        {
            puffTimer = 0.12f + (float)random.NextDouble() * 0.4f / (0.4f + loudAmount);
            SpawnSteam();
        }
        for (int i = 0; i < SteamCount; i++)
        {
            if (!steam[i].Active)
                continue;
            steam[i].Age += dt;
            if (steam[i].Age >= steam[i].Life)
            {
                steam[i].Active = false;
                continue;
            }
            steam[i].Pos += steam[i].Vel * dt;
        }
    }

    void SpawnSteam()
    {
        int slot = -1;
        for (int i = 0; i < SteamCount; i++)
        {
            if (!steam[i].Active)
            {
                slot = i;
                break;
            }
        }
        if (slot < 0)
            return;
        bool left = random.NextDouble() < 0.5;
        steam[slot].Active = true;
        steam[slot].Pos = new Vector2((left ? 100f : 960f) + (float)random.NextDouble() * 200f, 700f);
        steam[slot].Vel = new Vector2(((float)random.NextDouble() - 0.5f) * 30f, -(36f + (float)random.NextDouble() * 60f + 40f * loudAmount));
        steam[slot].Age = 0f;
        steam[slot].Life = 1.6f + (float)random.NextDouble() * 1.4f;
        steam[slot].Size = 16f + (float)random.NextDouble() * 18f;
    }

    void DrawDisc(Vector2 pos, float radius, Color color)
    {
        spriteBatch!.Draw(disc!, pos, null, color, 0f, new Vector2(128f, 128f), radius / 128f, SpriteEffects.None, 0f);
    }

    void DrawGear(in Gear gear)
    {
        Vector2 c = gear.Pos;
        float r = gear.Radius;
        int teeth = Math.Max(8, (int)gear.Teeth);
        for (int t = 0; t < teeth; t++)
        {
            float a = gear.Angle + t * MathF.Tau / teeth;
            Vector2 d = new(MathF.Cos(a), MathF.Sin(a));
            Vector2 p1 = c + d * (r - 3f);
            Vector2 p2 = c + d * (r + r * 0.17f);
            SceneUtil.DrawLine(spriteBatch!, pixel!, p1, p2, new Color(50, 47, 56), r * 0.13f);
        }
        DrawDisc(c, r, new Color(44, 42, 50));
        DrawDisc(c, r * 0.82f, new Color(15, 14, 18));
        for (int k = 0; k < 4; k++)
        {
            float a = gear.Angle + k * MathF.Tau / 4f;
            Vector2 d = new(MathF.Cos(a), MathF.Sin(a));
            SceneUtil.DrawLine(spriteBatch!, pixel!, c, c + d * r * 0.82f, new Color(38, 36, 44), r * 0.10f);
        }
        DrawDisc(c, r * 0.24f, new Color(54, 51, 60));
        DrawDisc(c, r * 0.10f, new Color(8, 7, 9));
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(10, 7, 7));
        if (spriteBatch == null || glow == null || disc == null || pixel == null)
            return;

        // Furnace glow behind the gears.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(glow, new Vector2(640f, 640f), null, new Color(180, 70, 20) * (0.25f + 0.45f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(9f, 3f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(140f, 680f), null, new Color(160, 55, 15) * (0.22f + 0.30f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(4f, 2f), SpriteEffects.None, 0f);
        spriteBatch.End();

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.LinearClamp);
        for (int i = 0; i < GearCount; i++)
            DrawGear(in gears[i]);
        spriteBatch.End();

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        for (int i = 0; i < SteamCount; i++)
        {
            if (!steam[i].Active)
                continue;
            float t = steam[i].Age / steam[i].Life;
            float a = MathF.Sin(t * MathF.PI) * (0.16f + 0.12f * loudAmount);
            float size = steam[i].Size + t * 60f;
            spriteBatch.Draw(glow, steam[i].Pos, null, new Color(150, 140, 140) * a, 0f, new Vector2(128f, 128f), size * 2f / 128f, SpriteEffects.None, 0f);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        glow?.Dispose();
        disc?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
