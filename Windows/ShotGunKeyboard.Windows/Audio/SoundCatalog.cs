//
//  SoundCatalog.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using System.Reflection;
using System.Text.Json;
using System.Text.Json.Serialization;
using ShotGunKeyboard.Core;

namespace ShotGunKeyboard.Audio;

/// <summary>One playable effect.</summary>
public sealed record SoundDescriptor(
    string Id,
    string Name,
    string PackId,
    float Gain,
    double Duration,
    /// <summary>Embedded resource name for built-ins, absolute path for imports.</summary>
    string Source,
    bool IsCustom);

/// <summary>A named group of related effects — the unit random mode draws from.</summary>
public sealed record SoundPack(
    string Id,
    string Name,
    string Symbol,
    string Blurb,
    IReadOnlyList<SoundDescriptor> Sounds)
{
    public bool IsCustom => Id == SoundCatalog.CustomPackId;
}

// ------------------------------------------------------------- manifest

internal sealed class ManifestRoot
{
    [JsonPropertyName("version")] public int Version { get; set; }
    [JsonPropertyName("packs")] public List<ManifestPack> Packs { get; set; } = new();
}

internal sealed class ManifestPack
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("symbol")] public string Symbol { get; set; } = "";
    [JsonPropertyName("blurb")] public string Blurb { get; set; } = "";
    [JsonPropertyName("sounds")] public List<ManifestSound> Sounds { get; set; } = new();
}

internal sealed class ManifestSound
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("file")] public string File { get; set; } = "";
    [JsonPropertyName("duration")] public double Duration { get; set; }
    [JsonPropertyName("gain")] public float? Gain { get; set; }
}

/// <summary>
/// Loads the packs embedded in the executable and merges in the user's imports.
/// </summary>
public sealed class SoundCatalog
{
    public const string CustomPackId = "custom";

    private List<SoundPack> _builtIn = new();

    public IReadOnlyList<SoundPack> Packs { get; private set; } = Array.Empty<SoundPack>();

    public IEnumerable<SoundDescriptor> AllSounds => Packs.SelectMany(p => p.Sounds);

    /// <summary>
    /// Resource names are normalised to forward slashes because the separator
    /// baked in by MSBuild depends on the machine the app was built on.
    /// </summary>
    private readonly Dictionary<string, string> _resources = new(StringComparer.OrdinalIgnoreCase);

    public SoundCatalog(Assembly? assembly = null)
    {
        assembly ??= Assembly.GetExecutingAssembly();
        foreach (var name in assembly.GetManifestResourceNames())
            _resources[name.Replace('\\', '/')] = name;

        _builtIn = LoadBuiltInPacks(assembly);
        Packs = _builtIn;
    }

    public Stream? OpenResource(string logicalName)
    {
        var key = logicalName.Replace('\\', '/');
        if (!_resources.TryGetValue(key, out var actual)) return null;
        return Assembly.GetExecutingAssembly().GetManifestResourceStream(actual);
    }

    // ------------------------------------------------------------ lookup

    public SoundPack? Pack(string id) => Packs.FirstOrDefault(p => p.Id == id);

    public SoundDescriptor? Sound(string id) =>
        Packs.SelectMany(p => p.Sounds).FirstOrDefault(s => s.Id == id);

    public SoundPack? PackContaining(string soundId) =>
        Packs.FirstOrDefault(p => p.Sounds.Any(s => s.Id == soundId));

    // ----------------------------------------------------- custom sounds

    /// <summary>
    /// Rebuilds the "My Sounds" pack from the persisted records, returning the
    /// ones whose file still exists so the caller can prune the rest.
    /// </summary>
    public List<CustomSoundRecord> RefreshCustomPack(IEnumerable<CustomSoundRecord> records)
    {
        var alive = new List<CustomSoundRecord>();
        var sounds = new List<SoundDescriptor>();

        foreach (var record in records)
        {
            var path = Path.Combine(AppSettings.CustomSoundsDirectory, record.FileName);
            if (!File.Exists(path)) continue;
            alive.Add(record);
            sounds.Add(new SoundDescriptor(
                record.Id, record.Name, CustomPackId, record.Gain, record.Duration, path, true));
        }

        var result = new List<SoundPack>(_builtIn);
        if (sounds.Count > 0)
            result.Add(new SoundPack(CustomPackId, "My Sounds", "folder",
                "Audio files you imported yourself.", sounds));

        Packs = result;
        return alive;
    }

    // ---------------------------------------------------------- manifest

    private List<SoundPack> LoadBuiltInPacks(Assembly assembly)
    {
        using var stream = OpenResource("Sounds/packs.json");
        if (stream is null) return new List<SoundPack>();

        using var reader = new StreamReader(stream);
        var manifest = JsonSerializer.Deserialize<ManifestRoot>(reader.ReadToEnd());
        if (manifest is null) return new List<SoundPack>();

        return manifest.Packs.Select(pack => new SoundPack(
            pack.Id, pack.Name, pack.Symbol, pack.Blurb,
            pack.Sounds.Select(s => new SoundDescriptor(
                s.Id, s.Name, pack.Id, s.Gain ?? 1f, s.Duration,
                "Sounds/" + s.File, false)).ToList())).ToList();
    }
}
