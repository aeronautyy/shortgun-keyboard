//
//  SoundEngine.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using NAudio.CoreAudioApi;
using NAudio.Wave;
using NAudio.Wave.SampleProviders;

namespace ShotGunKeyboard.Audio;

/// <summary>
/// Real-time playback of keystroke sounds.
///
/// <para>Design, all of it in service of "one key press = one sound, right now":
/// every sound is decoded once into a buffer in one canonical format, so no
/// decoding, file I/O or format conversion ever happens while typing; playing a
/// sound is adding a buffer reader to a running mixer, which is what lets
/// sounds overlap during fast typing instead of cutting each other off.</para>
///
/// <para>The keyboard hook must never block, so it only pushes onto a queue.
/// A dedicated worker thread does the mixer work.</para>
/// </summary>
public sealed class SoundEngine : IDisposable
{
    /// <summary>Simultaneous sounds. Well past what typing can produce.</summary>
    private const int MaxVoices = 24;

    /// <summary>Ignore triggers closer together than this — key chatter, repeat storms.</summary>
    private static readonly TimeSpan MinimumInterval = TimeSpan.FromMilliseconds(4);

    /// <summary>Imported files are clipped to this; a keystroke sound is a transient.</summary>
    public const double MaxSoundSeconds = 5.0;

    public static readonly WaveFormat CanonicalFormat =
        WaveFormat.CreateIeeeFloatWaveFormat(48000, 2);

    private readonly SoundCatalog _catalog;
    private readonly Dictionary<string, CachedSound> _cache = new(StringComparer.Ordinal);
    private readonly object _cacheLock = new();
    private readonly Random _random = new();

    private MixingSampleProvider? _mixer;
    private VolumeSampleProvider? _volume;
    private IWavePlayer? _output;

    private readonly SemaphoreSlim _signal = new(0);
    private Thread? _worker;
    private volatile bool _running;
    private int _pending;
    private DateTime _lastTrigger = DateTime.MinValue;

    private SoundDescriptor[] _activeSounds = Array.Empty<SoundDescriptor>();
    private volatile bool _randomMode;
    private volatile bool _pitchVariation = true;
    private float _volumeLevel = 0.7f;

    /// <summary>Set when the output device could not be opened at all.</summary>
    public string? LastError { get; private set; }

    public bool IsRunning => _output is not null;

    public SoundEngine(SoundCatalog catalog) => _catalog = catalog;

    // ------------------------------------------------------------ control

    public void Start()
    {
        if (_output is not null) return;

        try
        {
            _mixer = new MixingSampleProvider(CanonicalFormat) { ReadFully = true };
            _volume = new VolumeSampleProvider(_mixer) { Volume = _volumeLevel };
            _output = CreateOutput();
            _output.Init(_volume);
            _output.Play();
            LastError = null;
        }
        catch (Exception ex)
        {
            LastError = ex.Message;
            Cleanup();
            return;
        }

        _running = true;
        _worker = new Thread(WorkerLoop)
        {
            IsBackground = true,
            Name = "ShotGunKeyboard.Audio",
            Priority = ThreadPriority.AboveNormal,
        };
        _worker.Start();
    }

    /// <summary>
    /// WASAPI shared mode gives the lowest latency, but is refused by some
    /// exclusive-mode or virtual devices. WaveOut is the compatible fallback.
    /// </summary>
    private static IWavePlayer CreateOutput()
    {
        try
        {
            return new WasapiOut(AudioClientShareMode.Shared, useEventSync: true, latency: 40);
        }
        catch
        {
            return new WaveOutEvent { DesiredLatency = 60, NumberOfBuffers = 3 };
        }
    }

    public void Stop()
    {
        _running = false;
        _signal.Release();
        _worker?.Join(500);
        _worker = null;
        Cleanup();
    }

    private void Cleanup()
    {
        try { _output?.Stop(); } catch { /* device may already be gone */ }
        try { _output?.Dispose(); } catch { }
        _output = null;
        _mixer = null;
        _volume = null;
        Interlocked.Exchange(ref _pending, 0);
    }

    // ----------------------------------------------------------- settings

    public void SetVolume(double value)
    {
        _volumeLevel = (float)Math.Clamp(value, 0, 1);
        if (_volume is not null) _volume.Volume = _volumeLevel;
    }

    public void SetPitchVariation(bool enabled) => _pitchVariation = enabled;

    /// <summary>
    /// Sets what a keystroke plays, and warms the buffers so the first key press
    /// after a change is no slower than the rest.
    /// </summary>
    public void SetActiveSounds(IEnumerable<SoundDescriptor> sounds, bool random)
    {
        var list = sounds.ToArray();
        _activeSounds = list;
        _randomMode = random;

        // Preloading happens off the caller's thread: it decodes files.
        ThreadPool.QueueUserWorkItem(_ =>
        {
            foreach (var sound in list)
            {
                try { Load(sound); } catch { /* a bad file must not kill the app */ }
            }
        });
    }

    // ---------------------------------------------------------- playback

    /// <summary>
    /// Called for every key press. Must stay cheap — this runs on the keyboard
    /// hook thread, and anything slow here delays typing system-wide.
    /// </summary>
    public void PlayKeystroke()
    {
        if (!_running) return;
        if (Interlocked.Increment(ref _pending) > MaxVoices)
        {
            Interlocked.Decrement(ref _pending);
            return;
        }
        _signal.Release();
    }

    /// <summary>Plays a sound once, ignoring the active selection — used by the UI.</summary>
    public void Preview(SoundDescriptor sound)
    {
        ThreadPool.QueueUserWorkItem(_ =>
        {
            try { Fire(sound, allowPitchVariation: false); } catch { }
        });
    }

    private void WorkerLoop()
    {
        while (_running)
        {
            _signal.Wait();
            if (!_running) break;

            // Balances the increment in PlayKeystroke. Stop() also releases the
            // semaphore once, which is why this can legitimately go negative for
            // a moment; the clamp on the next increment handles it.
            Interlocked.Decrement(ref _pending);

            try
            {
                var now = DateTime.UtcNow;
                if (now - _lastTrigger < MinimumInterval) continue;
                _lastTrigger = now;

                var pool = _activeSounds;
                if (pool.Length == 0) continue;

                var sound = _randomMode && pool.Length > 1
                    ? pool[_random.Next(pool.Length)]
                    : pool[0];

                Fire(sound, _pitchVariation);
            }
            catch
            {
                // A single failed sound must never take the worker down.
            }
        }
    }

    private void Fire(SoundDescriptor descriptor, bool allowPitchVariation)
    {
        var mixer = _mixer;
        if (mixer is null) return;

        var sound = Load(descriptor);
        if (sound is null) return;

        var samples = sound.PickVariant(_random, allowPitchVariation);
        mixer.AddMixerInput(new CachedSoundSampleProvider(samples, CanonicalFormat));
    }

    // ------------------------------------------------------------ loading

    private CachedSound? Load(SoundDescriptor descriptor)
    {
        lock (_cacheLock)
        {
            if (_cache.TryGetValue(descriptor.Id, out var cached)) return cached;
        }

        float[] samples;
        try
        {
            samples = descriptor.IsCustom
                ? ReadFile(descriptor.Source)
                : ReadResource(descriptor.Source);
        }
        catch
        {
            return null;
        }
        if (samples.Length == 0) return null;

        var built = CachedSound.Build(samples, CanonicalFormat, descriptor.Gain);

        lock (_cacheLock)
        {
            _cache[descriptor.Id] = built;
            return built;
        }
    }

    public void InvalidateCache(string soundId)
    {
        lock (_cacheLock) _cache.Remove(soundId);
    }

    private float[] ReadResource(string resourceName)
    {
        using var stream = _catalog.OpenResource(resourceName);
        if (stream is null) return Array.Empty<float>();

        // Copy out first: WaveFileReader wants a seekable stream and manifest
        // resource streams are not always cheap to seek.
        using var memory = new MemoryStream();
        stream.CopyTo(memory);
        memory.Position = 0;

        using var reader = new WaveFileReader(memory);
        return ReadAll(Normalise(reader.ToSampleProvider()));
    }

    /// <summary>Reads any format Windows can decode, including MP3, M4A and FLAC.</summary>
    public static float[] ReadFile(string path)
    {
        using var reader = new AudioFileReader(path);
        return ReadAll(Normalise(reader));
    }

    /// <summary>Brings any input to the one format the mixer is wired for.</summary>
    private static ISampleProvider Normalise(ISampleProvider provider)
    {
        if (provider.WaveFormat.Channels > 2)
        {
            // Keep the first two channels; surround sources are vanishingly rare here.
            provider = new MultiplexingSampleProvider(new[] { provider }, 2);
        }
        else if (provider.WaveFormat.Channels == 1)
        {
            provider = new MonoToStereoSampleProvider(provider);
        }

        if (provider.WaveFormat.SampleRate != CanonicalFormat.SampleRate)
        {
            provider = new WdlResamplingSampleProvider(provider, CanonicalFormat.SampleRate);
        }
        return provider;
    }

    private static float[] ReadAll(ISampleProvider provider)
    {
        var limit = (int)(MaxSoundSeconds * provider.WaveFormat.SampleRate
                          * provider.WaveFormat.Channels);
        var buffer = new float[provider.WaveFormat.SampleRate * provider.WaveFormat.Channels];
        var collected = new List<float>(buffer.Length);

        int read;
        while ((read = provider.Read(buffer, 0, buffer.Length)) > 0)
        {
            for (var i = 0; i < read && collected.Count < limit; i++)
                collected.Add(buffer[i]);
            if (collected.Count >= limit) break;
        }
        return collected.ToArray();
    }

    public void Dispose() => Stop();
}
