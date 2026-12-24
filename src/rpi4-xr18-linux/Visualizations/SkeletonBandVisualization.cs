using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;
using System.Globalization;

namespace Rpi4Xr18Linux.Visualizations;

// Key 9: skeleton band in a graveyard. They stand still when quiet and play when loud.
sealed class SkeletonBandVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int StarCount = 110;

    struct Star
    {
        public Vector2 Pos;
        public float Phase;
        public float Size;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Star[] stars = new Star[StarCount];
    readonly Random random = new(9191);
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? disc;
    Texture2D? scene;
    Texture2D? guitar;
    Texture2D? bass;
    Texture2D? drum;
    Texture2D? dance;
    Texture2D? arm;
    Texture2D? logo;
    Texture2D? pixel;
    Vector2 guitarShoulder = new(98f, 98f);
    Vector2 bassShoulder = new(100f, 98f);
    Vector2 drumCenter = new(130f, 150f);
    float elapsedSeconds;
    float bouncePhase;
    float strumPhase;
    float logoCooldown = 40f;
    float logoUntil = -1f;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        disc = SceneUtil.Load(graphicsDevice, "disc.png");
        scene = SceneUtil.Load(graphicsDevice, "grave_scene.png");
        guitar = SceneUtil.Load(graphicsDevice, "skel_guitar.png");
        bass = SceneUtil.Load(graphicsDevice, "skel_bass.png");
        drum = SceneUtil.Load(graphicsDevice, "skel_drum.png");
        dance = SceneUtil.Load(graphicsDevice, "skel_dance.png");
        arm = SceneUtil.Load(graphicsDevice, "skel_arm.png");
        logo = SceneUtil.Load(graphicsDevice, "band_logo.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        string path = Path.Combine(AppContext.BaseDirectory, "Assets", "skel_meta.txt");
        foreach (string line in File.ReadAllLines(path))
        {
            string[] p = line.Split(' ', StringSplitOptions.RemoveEmptyEntries);
            if (p.Length < 3)
                continue;
            if (!float.TryParse(p[1], NumberStyles.Float, CultureInfo.InvariantCulture, out float x) ||
                !float.TryParse(p[2], NumberStyles.Float, CultureInfo.InvariantCulture, out float y))
                continue;
            if (p[0] == "guitar")
                guitarShoulder = new Vector2(x, y);
            else if (p[0] == "bass")
                bassShoulder = new Vector2(x, y);
            else if (p[0] == "drum")
                drumCenter = new Vector2(x, y);
        }

        for (int i = 0; i < StarCount; i++)
        {
            stars[i].Pos = new Vector2((float)random.NextDouble() * ScreenW, 8f + (float)random.NextDouble() * 380f);
            stars[i].Phase = (float)random.NextDouble() * MathF.Tau;
            stars[i].Size = 2f + (float)random.NextDouble() * 4f;
        }
        logoCooldown = 40f + (float)random.NextDouble() * 25f;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        bouncePhase += dt * (1.8f + 6.5f * loudAmount);
        strumPhase += dt * (3f + 12f * loudAmount);

        if (logoCooldown > 0f)
            logoCooldown -= dt;
        if (loud && logoCooldown <= 0f)
        {
            logoUntil = elapsedSeconds + 6f;
            logoCooldown = 55f + (float)random.NextDouble() * 25f;
        }
    }

    float Bounce(float offset, float amount)
    {
        return MathF.Abs(MathF.Sin(bouncePhase + offset)) * (1.5f + amount * loudAmount);
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(6, 7, 18));
        if (spriteBatch == null || logo == null || glow == null)
            return;

        // Backlight, stars and moon glow.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(glow, new Vector2(640f, 650f), null, new Color(120, 70, 170) * 0.30f, 0f,
            new Vector2(128f, 128f), new Vector2(13f, 5f), SpriteEffects.None, 0f);
        for (int i = 0; i < StarCount; i++)
        {
            float tw = 0.55f + 0.45f * MathF.Sin(elapsedSeconds * (0.6f + stars[i].Phase * 0.13f) + stars[i].Phase);
            spriteBatch.Draw(glow, stars[i].Pos, null, new Color(210, 220, 255) * (0.25f + 0.5f * tw), 0f,
                new Vector2(128f, 128f), stars[i].Size / 128f, SpriteEffects.None, 0f);
        }
        spriteBatch.Draw(glow, new Vector2(1090f, 110f), null, new Color(170, 190, 230) * 0.35f, 0f,
            new Vector2(128f, 128f), 2.0f, SpriteEffects.None, 0f);
        spriteBatch.End();

        // Moon, graveyard and the band.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(disc, new Vector2(1090f, 110f), null, new Color(218, 222, 208), 0f,
            new Vector2(128f, 128f), 0.34f, SpriteEffects.None, 0f);
        spriteBatch.Draw(scene, Vector2.Zero, Color.White);

        float b0 = Bounce(0f, 10f);
        float b1 = Bounce(1.1f, 10f);
        float b2 = Bounce(2.2f, 11f);
        float b3 = Bounce(3.3f, 8f);
        float t0 = MathF.Sin(bouncePhase) * 0.05f * loudAmount;
        float t1 = MathF.Sin(bouncePhase + 1.1f) * 0.05f * loudAmount;
        float t2 = MathF.Sin(bouncePhase + 2.2f) * 0.05f * loudAmount;

        // Dancer (back left).
        Vector2 dancerPos = new(300f, 665f - b0);
        spriteBatch.Draw(dance, dancerPos, null, Color.White, t0, new Vector2(90f, 272f), 1f, SpriteEffects.None, 0f);

        // Bass player.
        Vector2 bassPos = new(480f, 665f - b1);
        spriteBatch.Draw(bass, bassPos, null, Color.White, t1, new Vector2(90f, 272f), 1f, SpriteEffects.None, 0f);
        Vector2 bassShoulderWorld = SceneUtil.RotateAround(
            new Vector2(bassPos.X + bassShoulder.X - 90f, bassPos.Y + bassShoulder.Y - 272f), bassPos, t1);
        float bassArmAngle = 0.9f + MathF.Sin(strumPhase * 0.85f + 0.8f) * (0.05f + 0.45f * loudAmount);
        spriteBatch.Draw(arm, bassShoulderWorld, null, Color.White, bassArmAngle, new Vector2(10f, 22f), 1f, SpriteEffects.None, 0f);

        // Guitar player.
        Vector2 guitarPos = new(650f, 665f - b2);
        spriteBatch.Draw(guitar, guitarPos, null, Color.White, t2, new Vector2(90f, 272f), 1f, SpriteEffects.None, 0f);
        Vector2 guitarShoulderWorld = SceneUtil.RotateAround(
            new Vector2(guitarPos.X + guitarShoulder.X - 90f, guitarPos.Y + guitarShoulder.Y - 272f), guitarPos, t2);
        float guitarArmAngle = 0.95f + MathF.Sin(strumPhase) * (0.06f + 0.50f * loudAmount);
        spriteBatch.Draw(arm, guitarShoulderWorld, null, Color.White, guitarArmAngle, new Vector2(10f, 22f), 1f, SpriteEffects.None, 0f);

        // Drummer (with kit).
        Vector2 drumPos = new(880f, 665f - b3);
        spriteBatch.Draw(drum, drumPos, null, Color.White, 0f, new Vector2(130f, 220f), 1f, SpriteEffects.None, 0f);
        spriteBatch.End();

        // Rare band logo on the bass drum.
        if (elapsedSeconds < logoUntil)
        {
            float t = 6f - (logoUntil - elapsedSeconds);
            float env = MathF.Min(1f, t / 0.4f) * MathF.Min(1f, (6f - t) / 0.8f);
            float pulse = 0.8f + 0.2f * MathF.Sin(strumPhase * 2f);
            Vector2 logoPos = new(880f + drumCenter.X - 130f, 665f - b3 + drumCenter.Y - 220f);
            spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
            spriteBatch.Draw(glow, logoPos, null, new Color(255, 220, 140) * (0.30f * env), 0f,
                new Vector2(128f, 128f), 0.8f, SpriteEffects.None, 0f);
            spriteBatch.Draw(logo, logoPos, null, Color.White * (0.85f * env * pulse), 0f,
                new Vector2(logo.Width * 0.5f, logo.Height * 0.5f), 96f / logo.Width, SpriteEffects.None, 0f);
            spriteBatch.End();
        }
    }

    public void Dispose()
    {
        glow?.Dispose();
        disc?.Dispose();
        scene?.Dispose();
        guitar?.Dispose();
        bass?.Dispose();
        drum?.Dispose();
        dance?.Dispose();
        arm?.Dispose();
        logo?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
