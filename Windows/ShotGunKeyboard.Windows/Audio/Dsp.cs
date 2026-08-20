//
//  Dsp.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

namespace ShotGunKeyboard.Audio;

/// <summary>
/// Sample maths shared with the macOS build. Deliberately free of any Windows
/// or NAudio dependency so it can be exercised by the test suite on any OS.
/// </summary>
public static class Dsp
{
    /// <summary>
    /// Scales samples in place, never past full scale.
    ///
    /// Gain is baked into the samples rather than applied at the mixer because
    /// a quiet imported file needs lifting well above unity, which a volume
    /// control capped at 1.0 could never do.
    /// </summary>
    public static void ApplyGain(float[] samples, float gain)
    {
        if (samples.Length == 0) return;

        float peak = 0f;
        foreach (var s in samples) peak = Math.Max(peak, Math.Abs(s));
        if (peak <= 0f) return;

        var safe = Math.Min(Math.Max(gain, 0f), 0.99f / peak);
        if (Math.Abs(safe - 1f) < 0.001f) return;

        for (var i = 0; i < samples.Length; i++) samples[i] *= safe;
    }

    /// <summary>Peak, plus RMS over the opening window used for loudness matching.</summary>
    public static (float Peak, float OnsetRms) Measure(
        float[] samples, int channels, int sampleRate, double window = 0.06)
    {
        if (samples.Length == 0 || channels <= 0) return (0f, 0f);

        var count = Math.Min(samples.Length, (int)(window * sampleRate) * channels);
        if (count <= 0) count = Math.Min(samples.Length, channels);

        float peak = 0f;
        double energy = 0;
        for (var i = 0; i < samples.Length; i++) peak = Math.Max(peak, Math.Abs(samples[i]));
        for (var i = 0; i < count; i++) energy += (double)samples[i] * samples[i];

        return (peak, (float)Math.Sqrt(energy / count));
    }

    /// <summary>
    /// Linear-interpolating resampler used to pre-render pitch variants.
    /// Ratios above 1 play back faster and higher, exactly like tape speed.
    /// </summary>
    public static float[] Resample(float[] samples, int channels, double ratio)
    {
        if (ratio <= 0 || channels <= 0 || samples.Length < channels * 2) return samples;

        var inFrames = samples.Length / channels;
        var outFrames = (int)(inFrames / ratio);
        if (outFrames < 2) return samples;

        var output = new float[outFrames * channels];
        for (var frame = 0; frame < outFrames; frame++)
        {
            var position = frame * ratio;
            var index = (int)position;
            var fraction = (float)(position - index);

            for (var channel = 0; channel < channels; channel++)
            {
                var a = samples[index * channels + channel];
                var b = index + 1 < inFrames ? samples[(index + 1) * channels + channel] : 0f;
                output[frame * channels + channel] = a + (b - a) * fraction;
            }
        }
        return output;
    }

    /// <summary>
    /// Brings an imported file close to full scale, then corrects part of the
    /// way towards the reference onset level the built-in packs are matched to.
    /// Mirrors the maths in Tools/generate_sounds.py.
    /// </summary>
    public static float LevelMatchedGain(float peak, float onsetRms)
    {
        const float target = 0.155f;
        const float strength = 0.6f;

        var peakGain = 0.95f / Math.Max(peak, 0.0001f);
        var normalisedRms = Math.Max(onsetRms * peakGain, 0.0001f);
        var deltaDb = 20f * (float)Math.Log10(target / normalisedRms) * strength;
        deltaDb = Math.Clamp(deltaDb, -6f, 9f);

        var gain = peakGain * (float)Math.Pow(10, deltaDb / 20);
        return Math.Min(gain, 0.99f / Math.Max(peak, 0.0001f));
    }
}
