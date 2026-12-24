using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key B: laser projectors on a truss fan beams down over the stage.
// Color, strobe effect and sweep speed each change at random every few seconds.
sealed class LaserVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const float FloorY = 700f;
    const float EmitterY = 108f;
    // Each setting keeps its value for a random time in this range, then picks a new random value.
    const float ChangeMinSeconds = 2.5f;
    const float ChangeMaxSeconds = 4.5f;
    const float StrobeMaxSeconds = 1f;
    const float SlowStrobeRate = 4f;
    const float FastStrobeRate = 12f;
    const float StepHoldSeconds = 0.25f;
    const float StepOffSeconds = 0.25f;
    const float SlowSweepRate = 0.7f;
    const float FastSweepRate = 1.9f;
    static readonly float[] ProjX = { 240f, 440f, 640f, 840f, 1040f };
    static readonly Color[] BeamColors =
    {
        new Color(80, 255, 120),
        new Color(255, 70, 90),
        new Color(90, 150, 255),
        new Color(80, 240, 255),
        new Color(255, 90, 230),
    };

    enum ColorStyle
    {
        Multi,
        Single,
    }

    enum StrobeStyle
    {
        Solid,
        SlowStrobe,
        FastStrobe,
        Step,
    }

    enum MoveStyle
    {
        Slow,
        Fast,
    }

    static readonly Color[] WhitePixelData = { Color.White };
    readonly Random random = new();
    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? pixel;
    float elapsedSeconds;
    bool loud;
    float loudAmount;

    ColorStyle colorStyle = ColorStyle.Multi;
    float colorTimer;
    float colorHoldSeconds;
    Color singleColor = BeamColors[0];

    StrobeStyle strobeStyle = StrobeStyle.Solid;
    float strobeTimer;
    float strobeHoldSeconds;

    MoveStyle moveStyle = MoveStyle.Slow;
    float moveTimer;
    float moveHoldSeconds;

    float sweepPhase;
    float stepTimer;
    int stepCycle;
    readonly float[] stepOffsets = new float[ProjX.Length];

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);
        colorHoldSeconds = RandomHoldSeconds();
        strobeHoldSeconds = RandomHoldSeconds();
        moveHoldSeconds = RandomHoldSeconds();
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        // Color style: multi color or single random color.
        colorTimer += dt;
        if (colorTimer >= colorHoldSeconds)
        {
            colorTimer = 0f;
            colorHoldSeconds = RandomHoldSeconds();
            colorStyle = colorStyle == ColorStyle.Multi ? ColorStyle.Single : ColorStyle.Multi;
            if (colorStyle == ColorStyle.Single)
                singleColor = BeamColors[random.Next(BeamColors.Length)];
        }

        // Strobe style: solid, slow strobe, fast strobe or step.
        strobeTimer += dt;
        if (strobeTimer >= strobeHoldSeconds)
        {
            strobeTimer = 0f;
            strobeHoldSeconds = RandomHoldSeconds();
            strobeStyle = PickStrobeStyle(strobeStyle);
            // Strobe effects are limited to 1 second. Other effects use the random hold time.
            if (strobeStyle == StrobeStyle.SlowStrobe || strobeStyle == StrobeStyle.FastStrobe)
                strobeHoldSeconds = StrobeMaxSeconds;
            if (strobeStyle == StrobeStyle.Step)
            {
                stepTimer = 0f;
                stepCycle = -1;
            }
        }

        // Sweep speed: slow or fast.
        moveTimer += dt;
        if (moveTimer >= moveHoldSeconds)
        {
            moveTimer = 0f;
            moveHoldSeconds = RandomHoldSeconds();
            moveStyle = moveStyle == MoveStyle.Slow ? MoveStyle.Fast : MoveStyle.Slow;
        }
        // Beam sweep phase advances at its own speed, so the volume fade
        // does not change the beam speed.
        sweepPhase += dt * (moveStyle == MoveStyle.Fast ? FastSweepRate : SlowSweepRate);

        if (strobeStyle == StrobeStyle.Step)
        {
            stepTimer += dt;
            // Each hold period starts a new cycle with new beam positions.
            int cycle = (int)(stepTimer / (StepHoldSeconds + StepOffSeconds));
            if (cycle != stepCycle)
            {
                stepCycle = cycle;
                for (int i = 0; i < stepOffsets.Length; i++)
                    stepOffsets[i] = ((float)random.NextDouble() - 0.5f) * 1.24f;
            }
        }
    }

    float RandomHoldSeconds()
    {
        return ChangeMinSeconds + (float)random.NextDouble() * (ChangeMaxSeconds - ChangeMinSeconds);
    }

    // Solid is used 90% of the time. The other 10% picks slow strobe, fast strobe or step.
    StrobeStyle PickStrobeStyle(StrobeStyle current)
    {
        if (random.NextDouble() < 0.90)
            return StrobeStyle.Solid;
        StrobeStyle next;
        do
        {
            int pick = random.Next(3);
            next = pick == 0 ? StrobeStyle.SlowStrobe : pick == 1 ? StrobeStyle.FastStrobe : StrobeStyle.Step;
        }
        while (next == current);
        return next;
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(4, 4, 10));
        if (spriteBatch == null || glow == null || pixel == null)
            return;

        // Truss, projector housings and stage floor.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.LinearClamp);
        spriteBatch.Draw(pixel, new Rectangle(0, 68, ScreenW, 36), new Color(16, 16, 22));
        spriteBatch.Draw(pixel, new Rectangle(0, 64, ScreenW, 5), new Color(36, 36, 48));
        spriteBatch.Draw(pixel, new Rectangle(0, 104, ScreenW, 5), new Color(36, 36, 48));
        for (int x = 0; x < ScreenW; x += 64)
        {
            SceneUtil.DrawLine(spriteBatch, pixel, new Vector2(x, 104f), new Vector2(x + 32f, 68f), new Color(34, 34, 46), 3f);
            SceneUtil.DrawLine(spriteBatch, pixel, new Vector2(x + 32f, 104f), new Vector2(x + 64f, 68f), new Color(34, 34, 46), 3f);
        }
        for (int i = 0; i < ProjX.Length; i++)
            spriteBatch.Draw(pixel, new Rectangle((int)(ProjX[i] - 14f), 104, 28, 20), new Color(30, 30, 40));
        spriteBatch.Draw(pixel, new Rectangle(0, (int)FloorY, ScreenW, SceneUtil.ScreenH - (int)FloorY), new Color(8, 8, 14));
        spriteBatch.End();

        // Haze, beams and floor glow.
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        bool slowStrobe = strobeStyle == StrobeStyle.SlowStrobe;
        bool fastStrobe = strobeStyle == StrobeStyle.FastStrobe;
        bool strobe = slowStrobe || fastStrobe;
        bool step = strobeStyle == StrobeStyle.Step;
        float strobeRate = fastStrobe ? FastStrobeRate : SlowStrobeRate;
        float strobeOn = strobe ? ((elapsedSeconds * strobeRate) % 1f < 0.45f ? 1f : 0.06f) : 1f;
        // In step mode the beams hold still for 0.25 s, go off for 0.25 s, then move.
        float stepPhase = step ? stepTimer % (StepHoldSeconds + StepOffSeconds) : 0f;
        float stepOn = step ? (stepPhase < StepHoldSeconds ? 1f : 0f) : 1f;
        float modeOn = strobeOn * stepOn;
        float thickness = fastStrobe ? 2f : 1f;
        float hazeAlpha = (0.20f + 0.25f * loudAmount) * (strobe || step ? modeOn : 1f);
        Color hazeColor = colorStyle == ColorStyle.Single ? singleColor * 0.5f : new Color(70, 50, 130);
        spriteBatch.Draw(glow, new Vector2(640f, 620f), null, hazeColor * hazeAlpha, 0f, new Vector2(128f, 128f), new Vector2(9f, 2.4f), SpriteEffects.None, 0f);
        float beamAlpha = (0.30f + 0.55f * loudAmount) * modeOn;
        // Ray count and spacing are fixed, so beams only change with the sweep.
        // Volume changes brightness only, not position.
        const int rays = 3;
        const float raySpread = 0.20f;
        const float sweep = 0.62f;
        for (int i = 0; i < ProjX.Length; i++)
        {
            Vector2 src = new(ProjX[i], EmitterY);
            Color sourceGlow = BeamColor(i, 0);
            spriteBatch.Draw(glow, src, null, sourceGlow * ((0.5f + 0.4f * loudAmount) * modeOn), 0f, new Vector2(128f, 128f), 0.20f, SpriteEffects.None, 0f);
            for (int k = 0; k < rays; k++)
            {
                float spread = (k - (rays - 1) * 0.5f) * raySpread;
                float angleOffset = step ? stepOffsets[i] : MathF.Sin(sweepPhase + i * 1.3f) * sweep;
                float angle = MathF.PI * 0.5f + angleOffset + spread;
                float dx = MathF.Cos(angle);
                float dy = MathF.Sin(angle);
                if (dy < 0.1f)
                    continue;
                float t = (FloorY - src.Y) / dy;
                Vector2 end = new(src.X + dx * t, FloorY);
                Color c = BeamColor(i, k);
                SceneUtil.DrawLine(spriteBatch, pixel, src, end, c * (beamAlpha * 0.55f), strobe ? 5f * thickness : 5f);
                SceneUtil.DrawLine(spriteBatch, pixel, src, end, c * beamAlpha, strobe ? 2f * thickness : 2f);
                if (end.X > -40f && end.X < ScreenW + 40f)
                    spriteBatch.Draw(glow, end, null, c * ((0.40f + 0.35f * loudAmount) * modeOn), 0f, new Vector2(128f, 128f), new Vector2(1.1f, 0.30f), SpriteEffects.None, 0f);
            }
        }
        SceneUtil.DrawLine(spriteBatch, pixel, new Vector2(0f, FloorY), new Vector2(ScreenW, FloorY), new Color(70, 80, 140) * ((0.25f + 0.30f * loudAmount) * (strobe || step ? modeOn : 1f)), 2f);
        spriteBatch.End();
    }

    Color BeamColor(int projector, int ray)
    {
        if (colorStyle == ColorStyle.Single)
            return singleColor;
        return BeamColors[(projector + ray) % BeamColors.Length];
    }

    public void Dispose()
    {
        glow?.Dispose();
        pixel?.Dispose();
        spriteBatch?.Dispose();
    }
}
