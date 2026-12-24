using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key O: demon lord in a burning cathedral. The body, left wing and right
// wing are separate image layers. Wings flap faster with loudness, the body
// bobs and leans, eyes burn, lava glows on the floor and embers rise.
sealed class DemonVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int EmberCount = 170;
    const float BodyScale = 0.60f;
    const float WingScale = 0.42f;
    const float WingPivotX = 0.08f;
    const float WingPivotY = 0.88f;

    struct Ember
    {
        public Vector2 Pos;
        public float VelY;
        public float Phase;
        public float Size;
        public float Life;
        public float MaxLife;
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Ember[] embers = new Ember[EmberCount];
    readonly Random random = new(6661);
    SpriteBatch? spriteBatch;
    Texture2D? scene;
    Texture2D? body;
    Texture2D? wing;
    Texture2D? glow;
    Texture2D? pixel;
    float elapsedSeconds;
    bool loud;
    float loudAmount;
    float pulse;
    float flapPhase;
    float hitAge = 10f;
    float hitDir = 1f;
    float hitRoll;
    float flash;
    float spawnAccumulator;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        scene = SceneUtil.Load(graphicsDevice, "demon_hall.jpg");
        body = SceneUtil.Load(graphicsDevice, "demon_body.png");
        wing = SceneUtil.Load(graphicsDevice, "demon_wing.png");
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);

        for (int i = 0; i < EmberCount; i++)
        {
            embers[i].MaxLife = 0f;
            embers[i].Pos = new Vector2(-100f, -100f);
        }
    }

    void SpawnEmber(ref Ember e)
    {
        e.Pos = new Vector2((float)random.NextDouble() * ScreenW, ScreenH + 10f);
        e.VelY = -(35f + (float)random.NextDouble() * 45f) * (0.7f + 0.6f * loudAmount);
        e.Phase = (float)random.NextDouble() * MathF.Tau;
        e.MaxLife = 10.0f + (float)random.NextDouble() * 5.0f;
        e.Life = e.MaxLife;
        e.Size = 0.04f + (float)random.NextDouble() * 0.10f;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        bool wasLoud = loud;
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);
        pulse += (loudAmount - pulse) * MathF.Min(1f, dt * 1.5f);

        // Loud hit: wing snap, flash and a small lean.
        if (loud)
            hitAge += dt;
        if (loud && !wasLoud)
        {
            hitAge = 0f;
            hitDir = -hitDir;
            hitRoll = (float)random.NextDouble() * 2f - 1f;
            flash = 1f;
        }
        flash = MathF.Max(0f, flash - dt * 1.0f);
        // Wing flap runs at a constant slow speed; loudness does not change it.
        flapPhase += dt * 0.22f;

        // Spawn into free slots only, so each ember lives its full life.
        spawnAccumulator += dt * (loud ? 28f : 12f);
        while (spawnAccumulator >= 1f)
        {
            int start = random.Next(EmberCount);
            int slot = -1;
            for (int k = 0; k < EmberCount; k++)
            {
                int idx = (start + k) % EmberCount;
                if (embers[idx].Life <= 0f)
                {
                    slot = idx;
                    break;
                }
            }
            if (slot < 0)
            {
                spawnAccumulator = 0f;
                break;
            }
            SpawnEmber(ref embers[slot]);
            spawnAccumulator -= 1f;
        }
        for (int i = 0; i < EmberCount; i++)
        {
            Ember e = embers[i];
            if (e.Life <= 0f)
                continue;
            e.Life -= dt;
            e.Pos.Y += e.VelY * dt;
            e.Pos.X += MathF.Sin(elapsedSeconds * 0.4f + e.Phase) * 17f * dt;
            embers[i] = e;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(8, 2, 2));
        if (spriteBatch == null || scene == null || body == null || wing == null || glow == null || pixel == null)
            return;

        // Body pose.
        float bob = MathF.Sin(elapsedSeconds * 0.35f) * 3.5f + MathF.Sin(elapsedSeconds * 0.15f) * 2f;
        float kick = hitAge < 1.2f ? MathF.Sin(hitAge / 1.2f * MathF.PI) : 0f;
        float lean = MathF.Sin(elapsedSeconds * 0.2f) * 0.0175f + hitRoll * 0.025f * kick;
        float bodyScale = BodyScale * (1f + 0.018f * pulse);
        float baseY = 712f + bob + kick * 3f;
        float cx = 640f;
        float bodyW = body.Width * bodyScale;
        float bodyH = body.Height * bodyScale;
        float topY = baseY - bodyH;

        Vector2 bodyOrigin = new(body.Width * 0.5f, body.Height);
        Vector2 bodyPos = new(cx, baseY);

        // Shoulder pivots in screen space, following bob and lean.
        Vector2 shoulderL = new(cx - bodyW * 0.20f, topY + bodyH * 0.24f);
        Vector2 shoulderR = new(cx + bodyW * 0.20f, topY + bodyH * 0.24f);
        shoulderL = SceneUtil.RotateAround(shoulderL, bodyPos, lean);
        shoulderR = SceneUtil.RotateAround(shoulderR, bodyPos, lean);

        // Wing flap angle: slow spread plus pulse surge.
        float spread = 0.08f + 0.22f * MathF.Sin(flapPhase);
        float angR = spread;
        float angL = -angR;
        Vector2 wingOrigin = new(wing.Width * WingPivotX, wing.Height * WingPivotY);
        // A flipped sprite mirrors around its origin, so the left wing needs
        // the mirrored pivot to sit at the left shoulder.
        Vector2 wingOriginL = new(wing.Width * (1f - WingPivotX), wing.Height * WingPivotY);

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);
        // Layer 1: cathedral background.
        spriteBatch.Draw(scene, new Rectangle(0, 0, ScreenW, ScreenH), Color.White);
        // Hit flash on the background.
        if (flash > 0f)
        {
            byte fa = (byte)(Math.Clamp(flash * 0.16f, 0f, 1f) * 255f);
            spriteBatch.Draw(pixel, new Rectangle(0, 0, ScreenW, ScreenH), new Color((byte)255, (byte)120, (byte)60, fa));
        }
        // Solid black bars; the wings, body, glow and embers draw over them.
        spriteBatch.Draw(pixel, new Rectangle(0, 0, ScreenW, 44), Color.Black);
        spriteBatch.Draw(pixel, new Rectangle(0, ScreenH - 44, ScreenW, 44), Color.Black);
        // Layer 2: wings behind the body.
        spriteBatch.Draw(wing, shoulderL, null, Color.White, angL, wingOriginL, WingScale, SpriteEffects.FlipHorizontally, 0f);
        spriteBatch.Draw(wing, shoulderR, null, Color.White, angR, wingOrigin, WingScale, SpriteEffects.None, 0f);
        // Layer 3: demon body in front.
        spriteBatch.Draw(body, bodyPos, null, Color.White, lean, bodyOrigin, bodyScale, SpriteEffects.None, 0f);
        spriteBatch.End();

        // Light and fire.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        // Overall hellish red pulse from the hall.
        spriteBatch.Draw(glow, new Vector2(640f, 360f), null, new Color(255, 60, 30) * (0.05f + 0.10f * pulse), 0f, new Vector2(128f, 128f), new Vector2(14f, 8f), SpriteEffects.None, 0f);
        // Eye fire.
        Vector2 eyeL = SceneUtil.RotateAround(new Vector2(cx - bodyW * 0.085f, topY + bodyH * 0.105f), bodyPos, lean);
        Vector2 eyeR = SceneUtil.RotateAround(new Vector2(cx + bodyW * 0.085f, topY + bodyH * 0.105f), bodyPos, lean);
        float eyeA = 0.55f + 0.35f * pulse + 0.15f * MathF.Sin(elapsedSeconds * 0.55f);
        spriteBatch.Draw(glow, eyeL, null, new Color(255, 120, 40) * eyeA, 0f, new Vector2(128f, 128f), 0.55f + 0.25f * pulse, SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, eyeR, null, new Color(255, 120, 40) * eyeA, 0f, new Vector2(128f, 128f), 0.55f + 0.25f * pulse, SpriteEffects.None, 0f);
        // Chest lava glow follows the meter bands.
        for (int b = 0; b < 4; b++)
        {
            int idx = 10 + 18 * b;
            if (idx >= meters.Length)
                break;
            float lvl = Math.Clamp((meters[idx] - Meters.ValueMin) / (float)(Meters.ValueMax - Meters.ValueMin), 0f, 1f);
            float flick = 0.75f + 0.25f * MathF.Sin(elapsedSeconds * 0.6f + b * 1.7f);
            Vector2 c = new(cx + (b - 1.5f) * bodyW * 0.14f, topY + bodyH * (0.36f + 0.08f * (b % 2)));
            spriteBatch.Draw(glow, SceneUtil.RotateAround(c, bodyPos, lean), null, new Color(255, 110, 30) * ((0.10f + 0.45f * lvl) * flick), 0f, new Vector2(128f, 128f), 0.8f + 0.5f * lvl, SpriteEffects.None, 0f);
        }
        // Floor lava glow.
        spriteBatch.Draw(glow, new Vector2(320f, 690f), null, new Color(255, 90, 25) * (0.16f + 0.30f * pulse), 0f, new Vector2(128f, 128f), new Vector2(5.2f, 1.4f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(960f, 690f), null, new Color(255, 90, 25) * (0.16f + 0.30f * pulse), 0f, new Vector2(128f, 128f), new Vector2(5.2f, 1.4f), SpriteEffects.None, 0f);

        // Embers.
        for (int i = 0; i < EmberCount; i++)
        {
            Ember e = embers[i];
            if (e.Life <= 0f)
                continue;
            float u = e.Life / e.MaxLife;
            float a = MathF.Sin(u * MathF.PI);
            Color c = new Color(255, (int)(110f + 110f * u), 40);
            spriteBatch.Draw(glow, e.Pos, null, c * a, 0f, new Vector2(128f, 128f), e.Size, SpriteEffects.None, 0f);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        scene?.Dispose();
        body?.Dispose();
        wing?.Dispose();
        glow?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
