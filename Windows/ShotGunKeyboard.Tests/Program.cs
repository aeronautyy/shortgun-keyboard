//
//  Program.cs
//  ShotGun Keyboard for Windows — shared-logic tests
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using System.Reflection;
using ShotGunKeyboard.Audio;
using ShotGunKeyboard.Core;

var failures = 0;

void Check(bool ok, string label, string detail = "")
{
    Console.WriteLine($"{(ok ? "PASS" : "FAIL")}  {label}{(detail.Length > 0 ? "  — " + detail : "")}");
    if (!ok) failures++;
}

// ------------------------------------------------------------------ catalog

var catalog = new SoundCatalog(Assembly.GetExecutingAssembly());
Check(catalog.Packs.Count == 10, "catalog loads 10 packs", $"got {catalog.Packs.Count}");
Check(catalog.AllSounds.Count() == 34, "catalog loads 34 sounds", $"got {catalog.AllSounds.Count()}");
Check(catalog.Pack("shotgun") is not null, "shotgun pack resolves by id");
Check(catalog.Sound(AppSettings.DefaultSoundId) is not null,
    "the default sound exists", AppSettings.DefaultSoundId);
Check(catalog.PackContaining(AppSettings.DefaultSoundId)?.Id == "shotgun",
    "sound resolves back to its pack");

var missingGain = catalog.AllSounds.Where(s => s.Gain <= 0).ToList();
Check(missingGain.Count == 0, "every sound has a positive playback gain",
    string.Join(", ", missingGain.Select(s => s.Id)));

// Every sound in the manifest must have a matching embedded resource, or the
// app would look fine and then play silence.
var unresolved = new List<string>();
foreach (var sound in catalog.AllSounds)
{
    using var stream = catalog.OpenResource(sound.Source);
    if (stream is null || stream.Length == 0) unresolved.Add(sound.Id);
}
Check(unresolved.Count == 0, "every sound resolves to embedded audio",
    string.Join(", ", unresolved));

// ------------------------------------------------------------------- gain

var loud = new float[] { 0.9f, -0.95f, 0.5f };
Dsp.ApplyGain(loud, 4f);
Check(loud.All(v => Math.Abs(v) <= 1.0f), "gain never pushes past full scale",
    $"peak {loud.Max(Math.Abs):0.000}");

var quiet = new float[] { 0.02f, -0.02f, 0.01f };
var before = quiet.Max(Math.Abs);
Dsp.ApplyGain(quiet, 20f);
Check(quiet.Max(Math.Abs) > before * 5, "a quiet sound is genuinely boosted",
    $"{before:0.000} -> {quiet.Max(Math.Abs):0.000}");

var matched = Dsp.LevelMatchedGain(0.02f, 0.004f);
Check(matched > 4f, "level matching lifts a quiet import", $"gain {matched:0.0}x");
Check(matched * 0.02f <= 1.0f, "level matching still cannot clip",
    $"resulting peak {matched * 0.02f:0.000}");

// -------------------------------------------------------------- resampling

var tone = new float[960 * 2];
for (var i = 0; i < 960; i++)
{
    var v = (float)Math.Sin(i * 0.05) * 0.5f;
    tone[i * 2] = v;
    tone[i * 2 + 1] = v;
}
var faster = Dsp.Resample(tone, 2, 1.048);
var slower = Dsp.Resample(tone, 2, 0.955);
Check(faster.Length < tone.Length && slower.Length > tone.Length,
    "pitch variants change length in the right direction",
    $"{slower.Length} > {tone.Length} > {faster.Length}");
Check(faster.Length % 2 == 0 && slower.Length % 2 == 0,
    "resampling preserves stereo frame alignment");
Check(faster.Max(Math.Abs) > 0.3f, "a pitch variant keeps its signal",
    $"peak {faster.Max(Math.Abs):0.00}");

// ---------------------------------------------------------------- measure

var (peak, rms) = Dsp.Measure(tone, 2, 48000);
Check(peak > 0.45f && peak <= 0.5f, "peak measurement is right", $"{peak:0.000}");
Check(rms > 0.1f && rms < 0.5f, "onset RMS is plausible", $"{rms:0.000}");

// --------------------------------------------------------------- settings

var tempDir = Path.Combine(Path.GetTempPath(), "sgk-tests-" + Guid.NewGuid().ToString("N"));
Directory.CreateDirectory(tempDir);
var settingsPath = Path.Combine(tempDir, "settings.json");
try
{
    var first = AppSettings.Load(settingsPath);
    Check(first.IsFirstLaunch, "a fresh install reports first launch");
    Check(first.SoundsEnabled && first.Volume > 0, "defaults are sensible",
        $"enabled={first.SoundsEnabled} volume={first.Volume}");

    first.Volume = 0.42;
    first.RandomMode = true;
    first.SelectedSoundId = "drum.drum_kick";
    first.CustomSounds.Add(new CustomSoundRecord
    {
        Id = CustomSoundRecord.MakeId(), Name = "Test", FileName = "test.wav",
        Duration = 0.25, Gain = 1.5f,
    });
    first.Save();

    var second = AppSettings.Load(settingsPath);
    Check(!second.IsFirstLaunch, "the second launch is not reported as first");
    Check(Math.Abs(second.Volume - 0.42) < 0.0001, "volume round-trips", $"{second.Volume}");
    Check(second.RandomMode, "random mode round-trips");
    Check(second.SelectedSoundId == "drum.drum_kick", "selection round-trips");
    Check(second.CustomSounds.Count == 1 && second.CustomSounds[0].Name == "Test",
        "imported sounds round-trip");

    File.WriteAllText(settingsPath, "{ this is not json");
    var recovered = AppSettings.Load(settingsPath);
    Check(recovered.SoundsEnabled, "a corrupt settings file falls back to defaults rather than crashing");

    recovered.Volume = 0.9;
    recovered.ResetToDefaults();
    Check(Math.Abs(recovered.Volume - 0.7) < 0.0001, "reset restores the default volume");
}
finally
{
    try { Directory.Delete(tempDir, recursive: true); } catch { }
}

// ----------------------------------------------------------- custom packs

var records = new List<CustomSoundRecord>
{
    new() { Id = "custom.gone", Name = "Missing", FileName = "does-not-exist.wav" },
};
var alive = catalog.RefreshCustomPack(records);
Check(alive.Count == 0, "records whose file vanished are pruned");
Check(catalog.Pack(SoundCatalog.CustomPackId) is null,
    "an empty custom pack is not shown at all");
Check(catalog.Packs.Count == 10, "pruning leaves the built-in packs intact",
    $"got {catalog.Packs.Count}");

Console.WriteLine();
Console.WriteLine(failures == 0 ? "ALL CHECKS PASSED" : $"{failures} CHECK(S) FAILED");
return failures == 0 ? 0 : 1;
