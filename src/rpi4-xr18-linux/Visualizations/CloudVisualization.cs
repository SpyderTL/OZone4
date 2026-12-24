using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace Rpi4Xr18Linux.Visualizations;

// Key Q: the camera flies through daylight clouds. A clear blue sky sits
// behind a few separate transparent cloud images. The clouds rush toward
// the camera from the center. The images carry premultiplied alpha and
// draw with AlphaBlend. Loudness speeds up the flight.
sealed class CloudVisualization : IVisualization
{
    const int ScreenW = SceneUtil.ScreenW;
    const int ScreenH = SceneUtil.ScreenH;
    const int CloudCount = 250;
    const float Focal = 520f;
    const float FarZ = 150.0f;
    const float NearZ = 1.5f;
    const float BehindZ = -8.0f;
    const float SpawnZ = 149.5f;

    // Cloud images with premultiplied alpha, made by tools/CloudGenerator.cs.
    // 01-10 are large clouds; 11-20 are small puffs for close passes.
    static readonly string[] CloudFiles =
    {
        "cloud_r01.png", "cloud_r02.png", "cloud_r03.png", "cloud_r04.png",
        "cloud_r05.png", "cloud_r06.png", "cloud_r07.png", "cloud_r08.png",
        "cloud_r09.png", "cloud_r10.png",
        "cloud_r11.png", "cloud_r12.png", "cloud_r13.png", "cloud_r14.png",
        "cloud_r15.png", "cloud_r16.png", "cloud_r17.png", "cloud_r18.png",
        "cloud_r19.png", "cloud_r20.png",
    };

    // One world scale for every cloud image: world width = image pixel width
    // times this factor. All clouds keep their original pixel proportions in
    // world space, so a small image is a small cloud at the same scale.
    const float WorldUnitsPerPixel = 0.045f;

    struct Cloud
    {
        public int Tex;
        public float X;
        public float Y;
        public float Z;
        public float Width;
    }

    readonly Cloud[] clouds = new Cloud[CloudCount];
    readonly int[] order = new int[CloudCount];
    readonly Random random = new(4711);
    SpriteBatch? spriteBatch;
    Texture2D? backdrop;
    Texture2D[] cloudTex = Array.Empty<Texture2D>();
    float[] cloudWidths = Array.Empty<float>();
    Texture2D? pixel;
    float elapsedSeconds;
    bool loud;
    float loudAmount;
    float pulse;
    float roll;
    float rollTarget;
    float rollPhase;

    public void LoadContent(GraphicsDevice graphicsDevice)
    {
        spriteBatch = new SpriteBatch(graphicsDevice);
        backdrop = SceneUtil.Load(graphicsDevice, "cloud_sky.jpg");
        pixel = new Texture2D(graphicsDevice, 1, 1);
        pixel.SetData(new[] { Color.White });
        cloudTex = new Texture2D[CloudFiles.Length];
        cloudWidths = new float[CloudFiles.Length];
        for (int i = 0; i < CloudFiles.Length; i++)
        {
            cloudTex[i] = SceneUtil.Load(graphicsDevice, CloudFiles[i]);
            cloudWidths[i] = cloudTex[i].Width * WorldUnitsPerPixel;
        }

        // Spread the first clouds over the whole flight path.
        for (int i = 0; i < CloudCount; i++)
        {
            float z = NearZ + (float)random.NextDouble() * (FarZ - NearZ);
            Spawn(ref clouds[i], z);
        }
    }

    void Spawn(ref Cloud c, float z)
    {
        // About half use the large clouds; the rest use the small puffs.
        int tex;
        if (random.NextDouble() < 0.5)
            tex = random.Next(10);
        else
            tex = 10 + random.Next(CloudFiles.Length - 10);
        c.Tex = tex;
        c.Width = cloudWidths[tex];
        // Clouds spawn above or below the flight line, never straight ahead.
        // The vertical gap is larger than a cloud's half height, so a cloud
        // passes over or under the camera instead of through the center.
        c.X = ((float)random.NextDouble() * 2f - 1f) * 100.0f;
        float side = random.NextDouble() < 0.5 ? -1f : 1f;
        c.Y = side * (10.0f + (float)random.NextDouble() * 7.0f);
        c.Z = z;
    }

    public void Update(GameTime gameTime, ReadOnlySpan<int> meters)
    {
        float dt = (float)Math.Min(gameTime.ElapsedGameTime.TotalSeconds, 0.1);
        elapsedSeconds += dt;
        float level = SceneUtil.PeakLevel(meters);
        SceneUtil.UpdateLoud(level, dt, ref loud, ref loudAmount);
        pulse += (loudAmount - pulse) * MathF.Min(1f, dt * 2.5f);

        // Camera banking: the roll swings left and right like a plane while
        // music plays. When the music stops, the swing winds down and the
        // camera levels out.
        float activity = Math.Clamp(pulse * 4f, 0f, 1f);
        if (activity > 0.02f)
            rollPhase += dt;
        float rollSwing = MathF.Sin(rollPhase * 0.34f) * 0.055f + MathF.Sin(rollPhase * 0.19f + 1.3f) * 0.030f;
        rollTarget = rollSwing * activity;
        roll += (rollTarget - roll) * MathF.Min(1f, dt * 2.2f);

        // Forward flight runs at one fixed speed, whatever the loudness is.
        const float speed = 10.0f;
        for (int i = 0; i < CloudCount; i++)
        {
            Cloud c = clouds[i];
            c.Z -= speed * dt;
            // Clouds leave the view to the sides stay in flight. Only replace a
            // cloud once it is well behind the camera.
            if (c.Z <= BehindZ)
                // Respawn far away, where the cloud is fully faded out.
                Spawn(ref c, SpawnZ + (float)random.NextDouble() * 0.7f);
            clouds[i] = c;
        }

        // Draw order: far clouds first, close clouds last.
        for (int i = 0; i < CloudCount; i++)
            order[i] = i;
        for (int i = 1; i < CloudCount; i++)
        {
            int key = order[i];
            int j = i - 1;
            while (j >= 0 && clouds[order[j]].Z < clouds[key].Z)
            {
                order[j + 1] = order[j];
                j--;
            }
            order[j + 1] = key;
        }
    }

    public void Draw(GraphicsDevice graphicsDevice, ReadOnlySpan<int> meters)
    {
        graphicsDevice.Clear(new Color(96, 152, 214));
        if (spriteBatch == null || pixel == null || cloudTex.Length == 0)
            return;

        Vector2 center = new(ScreenW * 0.5f, ScreenH * 0.5f);
        // The roll comes from the banking swing (set in Update). Positive roll
        // turns the camera clockwise on screen and slides the camera right.
        // A camera that turns clockwise shows the world turning the other way.
        float viewRot = -roll;
        float shiftX = -roll * 1500f;
        float panX = MathF.Sin(elapsedSeconds * 0.08f) * 20f;

        spriteBatch.Begin(SpriteSortMode.Deferred, BlendState.NonPremultiplied, SamplerState.LinearClamp);

        // Giant cloud backdrop: far away, so it rolls and shifts less than the
        // clouds in front of it.
        if (backdrop != null)
        {
            float cover = MathF.Max(ScreenW * 1.22f / backdrop.Width, ScreenH * 1.22f / backdrop.Height);
            float bw = backdrop.Width * cover;
            float bh = backdrop.Height * cover;
            spriteBatch.Draw(backdrop, new Vector2(center.X + panX + shiftX * 0.5f, center.Y), null, Color.White, viewRot, new Vector2(backdrop.Width * 0.5f, backdrop.Height * 0.5f), cover, SpriteEffects.None, 0f);
        }

        float cosRoll = MathF.Cos(viewRot);
        float sinRoll = MathF.Sin(viewRot);
        for (int k = 0; k < CloudCount; k++)
        {
            Cloud c = clouds[order[k]];
            float z = c.Z;
            // Faded out and behind the camera: nothing to draw.
            if (z <= NearZ)
                continue;
            float px = center.X + shiftX + (c.X * cosRoll - c.Y * sinRoll) * (Focal / z);
            float py = center.Y + (c.X * sinRoll + c.Y * cosRoll) * (Focal / z);
            Texture2D tex = cloudTex[c.Tex];
            float scale = c.Width * (Focal / z) / tex.Width;
            float halfW = tex.Width * scale * 0.5f;
            float halfH = tex.Height * scale * 0.5f;
            if (px + halfW < 0f || px - halfW > ScreenW || py + halfH < 0f || py - halfH > ScreenH)
                continue;

            // Fade in quickly, far from the camera, and out as the cloud passes the lens.
            float farFade = Math.Clamp((SpawnZ + 1.0f - z) / 32.0f, 0f, 1f);
            // Fade out well before the cloud fills the view, so it never slams
            // into the camera.
            float nearFade = Math.Clamp((z - NearZ) / 3.5f, 0f, 1f);
            float alpha = farFade * nearFade;
            if (alpha <= 0.01f)
                continue;

            // Distant clouds are slightly cooler and softer; close clouds are bright white.
            float t = Math.Clamp((z - NearZ) / (FarZ - NearZ), 0f, 1f);
            byte r = (byte)(255 - 30 * t);
            byte g = (byte)(255 - 18 * t);
            byte b = (byte)(255 - 4 * t);
            byte a = (byte)(alpha * 255f);
            // Each cloud keeps a fixed place and a fixed upright pose in world
            // space. The camera roll turns the whole view, so on screen the
            // cloud turns by the roll angle and moves with the camera slide.
            spriteBatch.Draw(tex, new Vector2(px, py), null, new Color(r, g, b, a), viewRot, new Vector2(tex.Width * 0.5f, tex.Height * 0.5f), scale, SpriteEffects.None, 0f);
        }
        spriteBatch.End();
    }

    public void Dispose()
    {
        backdrop?.Dispose();
        pixel?.Dispose();
        for (int i = 0; i < cloudTex.Length; i++)
            cloudTex[i]?.Dispose();
        spriteBatch?.Dispose();
    }
}
