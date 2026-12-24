using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key 0: wall of amplifier stacks. Each speaker cone shows a meter from low (left)
// to high (right) frequency and a 3-row green VU light stack.
sealed class AmpWallVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const float StackBottom = 662f;
    const float CabW = 200f;
    const float CabH = 138f;
    const float CabGap = 5f;
    const int CabsPerStack = 4;
    const int SpeakersPerCab = 2;
    const int SpeakerCount = 8;
    const int MeterFirst = 10;
    const int MeterLast = 80;
    // Row 0 is the bottom row of cabs, row 3 is the top row.
    static readonly float[] LightDb = { -80f, -60f, -50f, -40f };
    const float UnitsPerDb = 256f;
    const float FollowPerSecond = 18f;
    const float VibrationAmount = 0.15f;
    const float VibrationSpeed = 90f;

    static readonly float[] StackX = { 130f, 332f, 948f, 1150f };
    static readonly Color GreenLight = new(40, 255, 80);
    static readonly Color OffLight = new(18, 30, 22);
    static readonly Color[] WhitePixelData = { Color.White };

    SpriteBatch? spriteBatch;
    Texture2D? glow;
    Texture2D? disc;
    Texture2D? pixel;
    float elapsedSeconds;
    bool loud;
    float loudAmount;

    readonly float[] speakerDb = new float[SpeakerCount];

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        glow = SceneUtil.Load(graphicsDevice, "glow.png");
        disc = SceneUtil.Load(graphicsDevice, "disc.png");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(WhitePixelData);
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);

        // Split meters 10..80 across the 8 speakers, left is low, right is high.
        int count = MeterLast - MeterFirst + 1;
        for (int i = 0; i < SpeakerCount; i++)
        {
            int first = MeterFirst + i * count / SpeakerCount;
            int end = MeterFirst + (i + 1) * count / SpeakerCount;
            int peak = Meters.ValueMin;
            for (int m = first; m < end && m < meters.Length; m++)
            {
                if (meters[m] > peak)
                    peak = meters[m];
            }
            // Meter value to dB: -25600 is -100 dB and 0 is 0 dB.
            float db = Math.Clamp(peak / UnitsPerDb, -100f, 0f);
            speakerDb[i] += (db - speakerDb[i]) * MathF.Min(1f, dt * FollowPerSecond);
        }
    }

    float CabTop(int k)
    {
        return StackBottom - (k + 1) * CabH - k * CabGap;
    }

    int SpeakerIndex(int s, int c)
    {
        return s * SpeakersPerCab + c;
    }

    Vector2 ConeCenter(int s, int c, int k)
    {
        float cx = StackX[s];
        float top = CabTop(k);
        float dx = c == 0 ? -45f : 45f;
        return new Vector2(cx + dx, top + CabH * 0.5f + 3f);
    }

    void DrawDisc(Vector2 pos, float radius, Color color)
    {
        spriteBatch!.Draw(disc!, pos, null, color, 0f, new Vector2(128f, 128f), radius / 128f, SpriteEffects.None, 0f);
    }

    bool LightOn(int row, float db)
    {
        return db >= LightDb[row];
    }

    void DrawCab(int s, int k)
    {
        float cx = StackX[s];
        float top = CabTop(k);
        spriteBatch!.Draw(pixel!, new Rectangle((int)(cx - CabW * 0.5f), (int)top, (int)CabW, (int)CabH), new Color(32, 29, 34));
        spriteBatch.Draw(pixel!, new Rectangle((int)(cx - CabW * 0.5f + 3f), (int)top + 3, (int)CabW - 6, (int)CabH - 6), new Color(48, 44, 52));
        spriteBatch.Draw(pixel!, new Rectangle((int)(cx - CabW * 0.5f + 9f), (int)top + 14, (int)CabW - 18, (int)CabH - 26), new Color(13, 12, 15));

        for (int c = 0; c < SpeakersPerCab; c++)
        {
            int idx = SpeakerIndex(s, c);
            Vector2 cone = ConeCenter(s, c, k);
            float db = speakerDb[idx];
            float amount = Math.Clamp((db + 80f) / 60f, 0f, 1f);
            float vibrate = MathF.Sin(elapsedSeconds * VibrationSpeed + idx * 1.3f);
            float scale = 1f + VibrationAmount * amount * vibrate;

            DrawDisc(cone, 34f * scale, new Color(44, 40, 48));
            DrawDisc(cone, 26f * scale, new Color(19, 18, 22));
            DrawDisc(cone, 9f * scale, new Color(46, 42, 50));

            // One VU light above each speaker cone. The row sets the dB threshold.
            bool on = LightOn(k, db);
            int x = (int)(cone.X - 7f);
            int y = (int)top + 22;
            spriteBatch.Draw(pixel!, new Rectangle(x, y, 14, 6), on ? GreenLight : OffLight);
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(9, 8, 11));
        if (spriteBatch == null || pixel == null || disc == null || glow == null)
            return;

        float pulse = 0.35f + 0.65f * loudAmount;
        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        spriteBatch.Draw(glow, new Vector2(640f, 400f), null, new Color(110, 35, 90) * (0.30f * pulse), 0f, new Vector2(128f, 128f), new Vector2(7f, 5f), SpriteEffects.None, 0f);
        spriteBatch.Draw(glow, new Vector2(640f, 60f), null, new Color(80, 55, 150) * (0.35f * pulse), 0f, new Vector2(128f, 128f), new Vector2(6f, 2.2f), SpriteEffects.None, 0f);
        spriteBatch.End();

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.AlphaBlend, SamplerState.LinearClamp);
        spriteBatch.Draw(pixel, new Rectangle(0, (int)StackBottom, ScreenW, SceneUtil.ScreenH - (int)StackBottom), new Color(15, 13, 17));
        for (int s = 0; s < StackX.Length; s++)
        {
            for (int k = 0; k < CabsPerStack; k++)
                DrawCab(s, k);
        }
        spriteBatch.End();

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.Additive, SamplerState.LinearClamp);
        for (int s = 0; s < StackX.Length; s++)
        {
            for (int k = 0; k < CabsPerStack; k++)
            {
                float top = CabTop(k);
                float cx = StackX[s];
                for (int c = 0; c < SpeakersPerCab; c++)
                {
                    int idx = SpeakerIndex(s, c);
                    Vector2 cone = ConeCenter(s, c, k);
                    if (LightOn(k, speakerDb[idx]))
                    {
                        float gy = top + 25f;
                        spriteBatch.Draw(glow, new Vector2(cone.X, gy), null, GreenLight * 0.55f, 0f, new Vector2(128f, 128f), new Vector2(0.20f, 0.09f), SpriteEffects.None, 0f);
                    }
                    float amount = Math.Clamp((speakerDb[idx] + 80f) / 60f, 0f, 1f);
                    float vib = 0.5f + 0.5f * MathF.Sin(elapsedSeconds * VibrationSpeed + idx * 1.3f);
                    spriteBatch.Draw(glow, new Vector2(cone.X, cone.Y + 6f), null, new Color(255, 130, 60) * (0.10f * amount * vib), 0f, new Vector2(128f, 128f), 1.5f, SpriteEffects.None, 0f);
                }
            }
            spriteBatch.Draw(glow, new Vector2(StackX[s], StackBottom + 20f), null, new Color(255, 100, 50) * (0.14f + 0.16f * loudAmount), 0f, new Vector2(128f, 128f), new Vector2(2.6f, 0.6f), SpriteEffects.None, 0f);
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
