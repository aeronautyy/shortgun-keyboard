//
//  AppSettings.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using System.Text.Json;
using System.Text.Json.Serialization;

namespace ShotGunKeyboard.Core;

/// <summary>A user-imported audio file, as remembered between launches.</summary>
public sealed class CustomSoundRecord
{
    public string Id { get; set; } = "";
    public string Name { get; set; } = "";
    /// <summary>File name inside the CustomSounds folder.</summary>
    public string FileName { get; set; } = "";
    public double Duration { get; set; }
    public float Gain { get; set; } = 1f;
    public DateTime ImportedAt { get; set; } = DateTime.UtcNow;

    public static string MakeId() => "custom." + Guid.NewGuid().ToString("N");
}

/// <summary>
/// Every persisted preference, written straight through to disk on change so a
/// crash or a forced quit never loses settings.
/// </summary>
public sealed class AppSettings
{
    public const string DefaultPackId = "shotgun";
    public const string DefaultSoundId = "shotgun.shotgun_blast";

    public bool SoundsEnabled { get; set; } = true;
    public string SelectedPackId { get; set; } = DefaultPackId;
    public string SelectedSoundId { get; set; } = DefaultSoundId;
    public bool RandomMode { get; set; }
    public double Volume { get; set; } = 0.7;
    public bool PitchVariation { get; set; } = true;
    public bool PlayOnKeyRepeat { get; set; }
    public bool PlayForModifiers { get; set; } = true;
    public bool HasLaunchedBefore { get; set; }
    public List<CustomSoundRecord> CustomSounds { get; set; } = new();

    [JsonIgnore]
    public bool IsFirstLaunch { get; private set; }

    // ------------------------------------------------------------ storage

    /// <summary>%APPDATA%\ShotGun Keyboard</summary>
    public static string DataDirectory
    {
        get
        {
            var dir = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                "ShotGun Keyboard");
            Directory.CreateDirectory(dir);
            return dir;
        }
    }

    public static string CustomSoundsDirectory
    {
        get
        {
            var dir = Path.Combine(DataDirectory, "CustomSounds");
            Directory.CreateDirectory(dir);
            return dir;
        }
    }

    public static string SettingsPath => Path.Combine(DataDirectory, "settings.json");

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
        DefaultIgnoreCondition = JsonIgnoreCondition.Never,
    };

    public static AppSettings Load(string? path = null)
    {
        path ??= SettingsPath;
        AppSettings settings;
        try
        {
            settings = File.Exists(path)
                ? JsonSerializer.Deserialize<AppSettings>(File.ReadAllText(path)) ?? new AppSettings()
                : new AppSettings();
        }
        catch
        {
            // A corrupt settings file must never stop the app from starting.
            settings = new AppSettings();
        }

        settings.IsFirstLaunch = !settings.HasLaunchedBefore;
        settings.HasLaunchedBefore = true;
        settings.Volume = Math.Clamp(settings.Volume, 0, 1);
        settings._path = path;
        settings.Save();
        return settings;
    }

    private string? _path;

    public void Save()
    {
        var path = _path ?? SettingsPath;
        try
        {
            // Write beside the target and swap in, so an interrupted write
            // cannot leave a half-written settings file behind.
            var temp = path + ".tmp";
            File.WriteAllText(temp, JsonSerializer.Serialize(this, JsonOptions));
            File.Move(temp, path, overwrite: true);
        }
        catch
        {
            // Losing a preference is not worth crashing over.
        }
    }

    /// <summary>Restores defaults, leaving imported sounds alone.</summary>
    public void ResetToDefaults()
    {
        SoundsEnabled = true;
        SelectedPackId = DefaultPackId;
        SelectedSoundId = DefaultSoundId;
        RandomMode = false;
        Volume = 0.7;
        PitchVariation = true;
        PlayOnKeyRepeat = false;
        PlayForModifiers = true;
        Save();
    }
}
