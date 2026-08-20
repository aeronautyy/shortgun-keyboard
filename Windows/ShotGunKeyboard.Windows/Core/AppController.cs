//
//  AppController.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using ShotGunKeyboard.Audio;

namespace ShotGunKeyboard.Core;

/// <summary>
/// Everything the app is, in one place: settings, the sound catalogue, the
/// keyboard hook and the audio engine, kept consistent with each other.
/// </summary>
public sealed class AppController : IDisposable
{
    public enum Status { On, Off, AudioUnavailable }

    public AppSettings Settings { get; }
    public SoundCatalog Catalog { get; }

    private readonly SoundEngine _engine;
    private readonly KeyboardHook _hook = new();

    /// <summary>Raised whenever something the UI displays has changed.</summary>
    public event Action? Changed;

    public AppController()
    {
        Settings = AppSettings.Load();
        Catalog = new SoundCatalog();
        _engine = new SoundEngine(Catalog);
        _hook.OnKeyPress = () => _engine.PlayKeystroke();
    }

    // ------------------------------------------------------------- state

    public Status CurrentStatus
    {
        get
        {
            if (!Settings.SoundsEnabled) return Status.Off;
            return _engine.IsRunning ? Status.On : Status.AudioUnavailable;
        }
    }

    public string StatusText => CurrentStatus switch
    {
        Status.On => "On",
        Status.Off => "Off",
        _ => "Audio unavailable",
    };

    public string? AudioError => _engine.LastError;

    public SoundPack? SelectedPack =>
        Catalog.Pack(Settings.SelectedPackId) ?? Catalog.Packs.FirstOrDefault();

    public SoundDescriptor? SelectedSound =>
        Catalog.Sound(Settings.SelectedSoundId) ?? SelectedPack?.Sounds.FirstOrDefault();

    public string CurrentSoundLabel =>
        Settings.RandomMode
            ? $"Random · {SelectedPack?.Name ?? "—"}"
            : SelectedSound?.Name ?? "—";

    // --------------------------------------------------------- lifecycle

    public void Bootstrap()
    {
        ReloadCustomSounds();
        NormalizeSelection();
        _engine.SetVolume(Settings.Volume);
        _engine.SetPitchVariation(Settings.PitchVariation);
        _hook.PlayForModifiers = Settings.PlayForModifiers;
        _hook.PlayOnKeyRepeat = Settings.PlayOnKeyRepeat;
        SyncRunState();
    }

    /// <summary>Starts or stops the hook and the audio engine to match the settings.</summary>
    public void SyncRunState()
    {
        if (Settings.SoundsEnabled)
        {
            _engine.Start();
            PushSelectionToEngine();
            if (!_hook.IsRunning) _hook.Start();
        }
        else
        {
            _hook.Stop();
            _engine.Stop();
        }
        Changed?.Invoke();
    }

    public void SetEnabled(bool enabled)
    {
        Settings.SoundsEnabled = enabled;
        Settings.Save();
        SyncRunState();
    }

    public void Shutdown()
    {
        _hook.Stop();
        _engine.Stop();
        Settings.Save();
    }

    // ---------------------------------------------------------- settings

    public void SetVolume(double value)
    {
        Settings.Volume = Math.Clamp(value, 0, 1);
        _engine.SetVolume(Settings.Volume);
        Settings.Save();
        Changed?.Invoke();
    }

    public void SetRandomMode(bool enabled)
    {
        Settings.RandomMode = enabled;
        Settings.Save();
        PushSelectionToEngine();
        Changed?.Invoke();
    }

    public void SetPitchVariation(bool enabled)
    {
        Settings.PitchVariation = enabled;
        _engine.SetPitchVariation(enabled);
        Settings.Save();
    }

    public void SetPlayForModifiers(bool enabled)
    {
        Settings.PlayForModifiers = enabled;
        _hook.PlayForModifiers = enabled;
        Settings.Save();
    }

    public void SetPlayOnKeyRepeat(bool enabled)
    {
        Settings.PlayOnKeyRepeat = enabled;
        _hook.PlayOnKeyRepeat = enabled;
        Settings.Save();
    }

    public bool LaunchAtLogin => Core.LaunchAtLogin.IsEnabled;

    public bool SetLaunchAtLogin(bool enabled)
    {
        var ok = Core.LaunchAtLogin.Set(enabled);
        Changed?.Invoke();
        return ok;
    }

    // --------------------------------------------------------- selection

    /// <summary>Keeps pack and sound pointing at things that actually exist.</summary>
    public void NormalizeSelection()
    {
        if (Catalog.Pack(Settings.SelectedPackId) is null)
            Settings.SelectedPackId = Catalog.Packs.FirstOrDefault()?.Id ?? AppSettings.DefaultPackId;

        var owner = Catalog.PackContaining(Settings.SelectedSoundId);
        if (owner is not null)
        {
            if (owner.Id != Settings.SelectedPackId) Settings.SelectedPackId = owner.Id;
        }
        else
        {
            var fallback = Catalog.Pack(Settings.SelectedPackId)?.Sounds.FirstOrDefault();
            if (fallback is not null) Settings.SelectedSoundId = fallback.Id;
        }
    }

    public void SelectPack(string packId)
    {
        var pack = Catalog.Pack(packId);
        if (pack is null) return;

        Settings.SelectedPackId = packId;
        if (!pack.Sounds.Any(s => s.Id == Settings.SelectedSoundId))
            Settings.SelectedSoundId = pack.Sounds.FirstOrDefault()?.Id ?? Settings.SelectedSoundId;

        Settings.Save();
        PushSelectionToEngine();
        Changed?.Invoke();
    }

    public void SelectSound(string soundId)
    {
        var sound = Catalog.Sound(soundId);
        if (sound is null) return;

        Settings.SelectedPackId = sound.PackId;
        Settings.SelectedSoundId = sound.Id;
        Settings.Save();
        PushSelectionToEngine();
        Changed?.Invoke();
    }

    public void SelectAndPreview(SoundDescriptor sound)
    {
        SelectSound(sound.Id);
        _engine.Preview(sound);
    }

    public void Preview(SoundDescriptor sound) => _engine.Preview(sound);

    /// <summary>Plays whatever a key press would currently produce.</summary>
    public void PreviewCurrent()
    {
        if (Settings.RandomMode && SelectedPack is { Sounds.Count: > 0 } pack)
        {
            _engine.Preview(pack.Sounds[Random.Shared.Next(pack.Sounds.Count)]);
        }
        else if (SelectedSound is { } sound)
        {
            _engine.Preview(sound);
        }
    }

    private void PushSelectionToEngine()
    {
        NormalizeSelection();
        if (Settings.RandomMode && SelectedPack is { Sounds.Count: > 0 } pack)
            _engine.SetActiveSounds(pack.Sounds, random: true);
        else if (SelectedSound is { } sound)
            _engine.SetActiveSounds(new[] { sound }, random: false);
        else
            _engine.SetActiveSounds(Array.Empty<SoundDescriptor>(), random: false);
    }

    // ----------------------------------------------------- custom sounds

    private void ReloadCustomSounds()
    {
        var alive = Catalog.RefreshCustomPack(Settings.CustomSounds);
        if (alive.Count != Settings.CustomSounds.Count)
        {
            Settings.CustomSounds = alive;
            Settings.Save();
        }
    }

    /// <summary>Returns the messages for anything that could not be imported.</summary>
    public List<string> ImportSounds(IEnumerable<string> paths)
    {
        var failures = new List<string>();
        var imported = new List<CustomSoundRecord>();

        foreach (var path in paths)
        {
            try
            {
                imported.Add(SoundImporter.Import(path));
            }
            catch (SoundImporter.ImportException ex)
            {
                failures.Add(ex.Message);
            }
            catch (Exception ex)
            {
                failures.Add($"{Path.GetFileName(path)}: {ex.Message}");
            }
        }

        if (imported.Count > 0)
        {
            Settings.CustomSounds.AddRange(imported);
            Settings.Save();
            ReloadCustomSounds();

            var first = Catalog.Sound(imported[0].Id);
            if (first is not null) SelectAndPreview(first);
        }

        Changed?.Invoke();
        return failures;
    }

    public void DeleteCustomSound(CustomSoundRecord record)
    {
        SoundImporter.Delete(record);
        _engine.InvalidateCache(record.Id);
        Settings.CustomSounds.RemoveAll(r => r.Id == record.Id);
        Settings.Save();
        ReloadCustomSounds();
        NormalizeSelection();
        PushSelectionToEngine();
        Changed?.Invoke();
    }

    public void RenameCustomSound(CustomSoundRecord record, string newName)
    {
        var trimmed = newName.Trim();
        if (trimmed.Length == 0) return;

        var match = Settings.CustomSounds.FirstOrDefault(r => r.Id == record.Id);
        if (match is null) return;

        match.Name = trimmed;
        Settings.Save();
        ReloadCustomSounds();
        Changed?.Invoke();
    }

    public void ResetSettings()
    {
        Settings.ResetToDefaults();
        NormalizeSelection();
        _engine.SetVolume(Settings.Volume);
        _engine.SetPitchVariation(Settings.PitchVariation);
        _hook.PlayForModifiers = Settings.PlayForModifiers;
        _hook.PlayOnKeyRepeat = Settings.PlayOnKeyRepeat;
        SyncRunState();
    }

    public void Dispose()
    {
        _hook.Dispose();
        _engine.Dispose();
    }
}
