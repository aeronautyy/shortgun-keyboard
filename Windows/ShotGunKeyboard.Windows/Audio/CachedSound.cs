//
//  CachedSound.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using NAudio.Wave;
using NAudio.Wave.SampleProviders;

namespace ShotGunKeyboard.Audio;

/// <summary>
/// A sound decoded once into memory, plus its pre-rendered pitch variants.
///
/// Decoding, resampling and gain all happen here at load time so that pressing
/// a key costs nothing but a buffer read.
/// </summary>
public sealed class CachedSound
{
    /// <summary>Index 0 is always the unshifted version.</summary>
    public IReadOnlyList<float[]> Variants { get; }

    public WaveFormat WaveFormat { get; }

    /// <summary>Playback-rate offsets (±5%) used when pitch variation is on.</summary>
    private static readonly double[] PitchRatios = { 1.0, 0.955, 0.977, 1.024, 1.048 };

    /// <summary>Longer sounds keep a single buffer — see the note in Build.</summary>
    private const double MaxPitchVariantSeconds = 1.0;

    private CachedSound(IReadOnlyList<float[]> variants, WaveFormat format)
    {
        Variants = variants;
        WaveFormat = format;
    }

    public float[] PickVariant(Random random, bool allowPitchVariation) =>
        allowPitchVariation && Variants.Count > 1
            ? Variants[random.Next(Variants.Count)]
            : Variants[0];

    public static CachedSound Build(float[] samples, WaveFormat format, float gain)
    {
        Dsp.ApplyGain(samples, gain);

        var variants = new List<float[]> { samples };

        // Pitch variants cost four extra copies of the sound. Worth it for a
        // 40 ms click, where repetition is obvious; wasteful for a long import
        // that would barely benefit.
        var seconds = samples.Length / (double)(format.SampleRate * format.Channels);
        if (seconds <= MaxPitchVariantSeconds)
        {
            for (var i = 1; i < PitchRatios.Length; i++)
                variants.Add(Dsp.Resample(samples, format.Channels, PitchRatios[i]));
        }

        return new CachedSound(variants, format);
    }
}

/// <summary>Plays one <see cref="CachedSound"/> buffer exactly once.</summary>
public sealed class CachedSoundSampleProvider : ISampleProvider
{
    private readonly float[] _samples;
    private int _position;

    public CachedSoundSampleProvider(float[] samples, WaveFormat format)
    {
        _samples = samples;
        WaveFormat = format;
    }

    public WaveFormat WaveFormat { get; }

    public int Read(float[] buffer, int offset, int count)
    {
        var remaining = _samples.Length - _position;
        var toCopy = Math.Min(remaining, count);
        if (toCopy <= 0) return 0;   // returning 0 lets the mixer drop this voice

        Array.Copy(_samples, _position, buffer, offset, toCopy);
        _position += toCopy;
        return toCopy;
    }
}
