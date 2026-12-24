using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key F: forge anvil. The hammer strikes the glowing metal when the music is loud.
sealed class AnvilVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int SparkCount = 140;
    const float RestAngle = 3.38f;
    const float HitAngle = 2.481f;
    const float HammerLength = 431f;
    const float ImpactPhase = 0.18f;
    const float ReturnPhase = 0.45f;
    static readonly Vector2 Pivot = new(1000f, 150f);
    static readonly Vector2 HitPoint = new(660f, 414f);

    struct Spark
    {
        public bool Active;
        public Vector2 Pos;
        public Vector2 Vel;
        public float Age;
        public float Life;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Spark[] sparks = new Spark[SparkCount];
    readonly Random random = new(1212);
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? disc;
    Texture2D? pixel;
    float elapsedSeconds;
    float phase;
    float prevPhase;
    float flash;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        disc = SceneUtil.Load(graphicsDevice, "disc.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);
    }

    static float HammerState(float p)
    {
        if (p < ImpactPhase)
            return p / ImpactPhase;
        if (p < ReturnPhase)
            return 1f - (p - ImpactPhase) / (ReturnPhase - ImpactPhase);
        return 0f;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        prevPhase = phase;
        phase += dt * (0.35f + 1.15f * loudAmount);
        if (phase >= 1f)
            phase -= 1f;
        if (prevPhase < ImpactPhase && phase >= ImpactPhase)
            Impact();
        flash = MathF.Max(0f, flash - dt * 5.5f);

        for (int i = 0; i < SparkCount; i++)
        {
            if (!sparks[i].Active)
                continue;
            sparks[i].Age += dt;
            if (sparks[i].Age >= sparks[i].Life)
            {
                sparks[i].Active = false;
                continue;
            }
            sparks[i].Pos += sparks[i].Vel * dt;
            sparks[i].Vel.Y += 620f * dt;
        }
    }

    void Impact()
    {
        flash = 1f;
        int count = 26 + (int)(30f * loudAmount);
        for (int n = 0; n < count; n++)
        {
            int slot = -1;
            for (int i = 0; i < SparkCount; i++)
            {
                if (!sparks[i].Active)
                {
                    slot = i;
                    break;
                }
            }
            if (slot < 0)
                return;
            float angle = -MathF.PI * (0.12f + 0.76f * (float)random.NextDouble());
            float speed = 180f + (float)random.NextDouble() * 420f;
            sparks[slot].Active = true;
            sparks[slot].Pos = HitPoint + new Vector2(((float)random.NextDouble() - 0.5f) * 20f, ((float)random.NextDouble() - 0.5f) * 10f);
            sparks[slot].Vel = new Vector2(MathF.Cos(angle) * speed, MathF.Sin(angle) * speed);
            sparks[slot].Age = 0f;
            sparks[slot].Life = 0.3f + (float)random.NextDouble() * 0.6f;
        }
    }

    void DrawDisc(Vector2 pos, float radius, Color color)
    {
        spriteBatch!.Draw(disc!, pos, null, color, 0f, new Vector2(128f, 128f), radius / 128f, SpriteEffects.None, 0f);
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(10, 5, 4));
        if (spriteBatch == null || glow == null || disc == null || pixel == null)
            return;

        // Forge glow behind the anvil.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(glow, new Vector2(640f, 520f), null, new Color(170, 60, 22) * (0.22f + 0.30f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(8.5f, 3.4f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(640f, 700f), null, new Color(120, 45, 18) * (0.20f + 0.25f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(9f, 1.6f), SpriteEffects.None, 0f);
        spriteBatch.End();

        // Stump, anvil and hammer silhouettes.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.LinearClamp);
        Color sil = new(7, 6, 9);
        spriteBatch.Draw(pixel, new Rectangle(585, 545, 110, 95), new Color(26, 18, 14));
        spriteBatch.Draw(pixel, new Rectangle(540, 512, 200, 32), sil);
        spriteBatch.Draw(pixel, new Rectangle(604, 468, 72, 46), sil);
        spriteBatch.Draw(pixel, new Rectangle(520, 428, 240, 42), sil);
        DrawDisc(new Vector2(520f, 449f), 21f, sil);

        float s = HammerState(phase);
        float angle = RestAngle + (HitAngle - RestAngle) * s;
        Vector2 dir = new(MathF.Cos(angle), MathF.Sin(angle));
        Vector2 head = Pivot + dir * HammerLength;
        SceneUtil.DrawLine(spriteBatch, pixel, Pivot, head, new Color(12, 10, 12), 15f);
        spriteBatch.Draw(pixel, head, null, new Color(9, 8, 11), angle + MathF.PI * 0.5f, new Vector2(0.5f, 0.5f), new Vector2(128f, 58f), SpriteEffects.None, 0f);
        DrawDisc(Pivot, 16f, new Color(22, 18, 16));
        spriteBatch.End();

        // Hot workpiece, impact flash and sparks.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(glow, new Vector2(665f, 423f), null, new Color(255, 140, 55) * (0.30f + 0.30f * loudAmount + 0.5f * flash), 0f, new Vector2(128f, 128f), new Vector2(2.2f, 0.42f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(665f, 423f), null, new Color(255, 230, 170) * (0.20f + 0.45f * flash), 0f, new Vector2(128f, 128f), new Vector2(1.2f, 0.22f), SpriteEffects.None, 0f);
        if (flash > 0.01f)
        {
            float fs = 2.4f + 1.4f * (1f - flash);
            spriteBatch.Draw(glow, HitPoint, null, new Color(255, 225, 170) * (0.85f * flash), 0f, new Vector2(128f, 128f), new Vector2(fs, fs), SpriteEffects.None, 0f);
        }
        for (int i = 0; i < SparkCount; i++)
        {
            if (!sparks[i].Active)
                continue;
            float t = sparks[i].Age / sparks[i].Life;
            float a = 1f - t;
            Vector2 tail = sparks[i].Pos - sparks[i].Vel * 0.025f;
            SceneUtil.DrawLine(spriteBatch, pixel, tail, sparks[i].Pos, new Color(255, 170, 60) * (0.8f * a), 2.4f);
            spriteBatch.Draw(glow, sparks[i].Pos, null, new Color(255, 210, 120) * a, 0f, new Vector2(128f, 128f), 0.07f + 0.07f * a, SpriteEffects.None, 0f);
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
