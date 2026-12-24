using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key 4: night campfire between pine silhouettes. Flames and embers grow with loudness.
sealed class CampfireVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const float FireX = 640f;
    const float FireY = 652f;
    const int EmberCount = 48;
    const int SmokeCount = 30;
    const int StarCount = 150;

    sealed class Particle
    {
        public bool Active;
        public Vector2 Pos;
        public Vector2 Vel;
        public float Age;
        public float Life;
        public float Size;
        public float Phase;
    }

    struct Star
    {
        public Vector2 Pos;
        public float Phase;
        public float Size;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Particle[] embers = new Particle[EmberCount];
    readonly Particle[] smoke = new Particle[SmokeCount];
    readonly Star[] stars = new Star[StarCount];
    readonly Random random = new(4711);
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? scene;
    Texture2D? pixel;
    float elapsedSeconds;
    float emberTimer;
    float smokeTimer;
    float nextStar = 14f;
    float starAge = -1f;
    Vector2 starStart;
    Vector2 starDir;
    bool loud;
    float loudAmount;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        scene = SceneUtil.Load(graphicsDevice, "camp_scene.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);
        for (int i = 0; i < StarCount; i++)
        {
            stars[i].Pos = new Vector2((float)random.NextDouble() * ScreenW, (float)random.NextDouble() * 420f + 10f);
            stars[i].Phase = (float)random.NextDouble() * MathF.Tau;
            stars[i].Size = 2.5f + (float)random.NextDouble() * 4.5f;
        }
        for (int i = 0; i < EmberCount; i++)
            embers[i] = new Particle();
        for (int i = 0; i < SmokeCount; i++)
            smoke[i] = new Particle();
        nextStar = 14f + (float)random.NextDouble() * 16f;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        emberTimer -= dt;
        if (emberTimer <= 0f)
        {
            emberTimer = 0.05f + (float)random.NextDouble() * (0.10f + 0.25f * (1f - loudAmount));
            SpawnParticle(embers, false);
        }
        smokeTimer -= dt;
        if (smokeTimer <= 0f)
        {
            smokeTimer = 0.18f + (float)random.NextDouble() * (0.35f + 0.45f * loudAmount);
            SpawnParticle(smoke, true);
        }
        UpdateParticles(embers, dt);
        UpdateParticles(smoke, dt);

        // Rare shooting star while the music is loud.
        if (loud && elapsedSeconds >= nextStar)
        {
            starAge = 0f;
            starStart = new Vector2(180f + (float)random.NextDouble() * 900f, 30f + (float)random.NextDouble() * 180f);
            float ang = 2.2f + (float)random.NextDouble() * 0.8f;
            starDir = new Vector2(MathF.Cos(ang), MathF.Sin(ang));
            nextStar = elapsedSeconds + 18f + (float)random.NextDouble() * 22f;
        }
        if (starAge >= 0f)
        {
            starAge += dt;
            if (starAge > 0.9f)
                starAge = -1f;
        }
    }

    void SpawnParticle(Particle[] pool, bool isSmoke)
    {
        Particle? p = null;
        for (int i = 0; i < pool.Length; i++)
        {
            if (!pool[i].Active)
            {
                p = pool[i];
                break;
            }
        }
        if (p == null)
            return;
        p.Active = true;
        p.Age = 0f;
        p.Phase = (float)random.NextDouble() * MathF.Tau;
        if (isSmoke)
        {
            p.Pos = new Vector2(FireX + ((float)random.NextDouble() - 0.5f) * 30f, FireY - 120f - loudAmount * 60f);
            p.Vel = new Vector2(-18f - (float)random.NextDouble() * 26f, -(26f + (float)random.NextDouble() * 22f + loudAmount * 18f));
            p.Life = 2.6f + (float)random.NextDouble() * 1.4f;
            p.Size = (26f + (float)random.NextDouble() * 18f) * (1f + loudAmount * 0.5f);
        }
        else
        {
            p.Pos = new Vector2(FireX + ((float)random.NextDouble() - 0.5f) * 60f, FireY - 10f - (float)random.NextDouble() * 40f * (0.4f + loudAmount));
            p.Vel = new Vector2(((float)random.NextDouble() - 0.5f) * 60f, -(70f + (float)random.NextDouble() * 140f) * (0.5f + 0.7f * loudAmount));
            p.Life = 1.0f + (float)random.NextDouble() * 1.4f;
            p.Size = 4f + (float)random.NextDouble() * 5f;
        }
    }

    void UpdateParticles(Particle[] pool, float dt)
    {
        for (int i = 0; i < pool.Length; i++)
        {
            Particle p = pool[i];
            if (!p.Active)
                continue;
            p.Age += dt;
            if (p.Age >= p.Life)
            {
                p.Active = false;
                continue;
            }
            p.Pos.X += (p.Vel.X + MathF.Sin(elapsedSeconds * 2.2f + p.Phase) * 14f) * dt;
            p.Pos.Y += p.Vel.Y * dt;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(5, 8, 17));
        if (spriteBatch == null || pixel == null)
            return;

        // Night sky: horizon glow and stars.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(glow, new Vector2(640f, 640f), null, new Color(40, 70, 130) * 0.35f, 0f,
            new Vector2(128f, 128f), new Vector2(12f, 5f), SpriteEffects.None, 0f);
        for (int i = 0; i < StarCount; i++)
        {
            float tw = 0.55f + 0.45f * MathF.Sin(elapsedSeconds * (0.7f + stars[i].Phase * 0.15f) + stars[i].Phase);
            spriteBatch.Draw(glow, stars[i].Pos, null, new Color(200, 215, 255) * (0.25f + 0.55f * tw), 0f,
                new Vector2(128f, 128f), stars[i].Size / 128f, SpriteEffects.None, 0f);
        }
        spriteBatch.End();

        // Pine silhouettes and ground.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        spriteBatch.Draw(scene, Vector2.Zero, Color.White);
        spriteBatch.End();

        // Crossed logs of the campfire.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.LinearClamp);
        spriteBatch.Draw(pixel, new Vector2(FireX - 46f, FireY - 2f), null, new Color(26, 15, 9, 255), 0.30f,
            new Vector2(0f, 0.5f), new Vector2(116f, 14f), SpriteEffects.None, 0f);
        spriteBatch.Draw(pixel, new Vector2(FireX + 46f, FireY), null, new Color(20, 12, 8, 255), -0.30f,
            new Vector2(0f, 0.5f), new Vector2(116f, 13f), SpriteEffects.None, 0f);
        spriteBatch.End();

        // Fire glow, smoke, flames, embers and the rare shooting star.
        float f = 0.45f + 0.75f * loudAmount;
        float flick = 0.88f + 0.12f * MathF.Sin(elapsedSeconds * 11f) + 0.06f * MathF.Sin(elapsedSeconds * 17.3f + 1f);
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(glow, new Vector2(FireX, FireY - 40f), null, new Color(255, 120, 40) * (0.34f * f * flick), 0f,
            new Vector2(128f, 128f), new Vector2(3.4f * f, 2.6f * f), SpriteEffects.None, 0f);
        for (int i = 0; i < SmokeCount; i++)
        {
            Particle p = smoke[i];
            if (!p.Active)
                continue;
            float t = p.Age / p.Life;
            float a = MathF.Sin(t * MathF.PI) * 0.26f;
            float size = p.Size + t * 110f;
            spriteBatch.Draw(glow, p.Pos, null, new Color(105, 112, 130) * a, 0f,
                new Vector2(128f, 128f), size / 128f, SpriteEffects.None, 0f);
        }
        for (int i = 0; i < 9; i++)
        {
            float k = i / 8f;
            float wob = MathF.Sin(elapsedSeconds * (5.2f + i * 0.7f) + i * 1.3f) * (6f + 10f * k);
            float x = FireX + wob;
            float y = FireY - 14f - i * (10f + 7f * f);
            float size = (54f - 24f * k) * f * flick * (1f - 0.25f * k);
            Color c = i < 3 ? new Color(255, 200, 90) : (i < 6 ? new Color(255, 140, 45) : new Color(255, 80, 25));
            spriteBatch.Draw(glow, new Vector2(x, y), null, c * (0.5f - 0.22f * k), 0f,
                new Vector2(128f, 128f), new Vector2(size / 128f, size * 1.35f / 128f), SpriteEffects.None, 0f);
        }
        for (int i = 0; i < EmberCount; i++)
        {
            Particle p = embers[i];
            if (!p.Active)
                continue;
            float t = p.Age / p.Life;
            float a = (1f - t) * (0.75f + 0.25f * MathF.Sin(elapsedSeconds * 15f + p.Phase));
            spriteBatch.Draw(glow, p.Pos, null, new Color(255, 160, 60) * a, 0f,
                new Vector2(128f, 128f), p.Size * 2f / 128f, SpriteEffects.None, 0f);
        }
        if (starAge >= 0f)
        {
            float t = starAge / 0.9f;
            Vector2 head = starStart + starDir * (starAge * 520f);
            Vector2 tail = head - starDir * (120f * (1f - t * 0.4f));
            float a = MathF.Min(1f, starAge / 0.12f) * (1f - t);
            SceneUtil.DrawLine(spriteBatch, pixel, tail, head, new Color(220, 235, 255) * (0.9f * a), 3f);
            spriteBatch.Draw(glow, head, null, new Color(220, 235, 255) * a, 0f,
                new Vector2(128f, 128f), 0.22f, SpriteEffects.None, 0f);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        glow?.Dispose();
        scene?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
