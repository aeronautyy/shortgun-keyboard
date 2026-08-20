//
//  SoundImporter.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using ShotGunKeyboard.Core;

namespace ShotGunKeyboard.Audio;

/// <summary>
/// Copies user-supplied audio into the app's own storage and works out a
/// sensible playback level for it.
/// </summary>
public static class SoundImporter
{
    public const string FileDialogFilter =
        "Audio files|*.wav;*.mp3;*.m4a;*.aac;*.aiff;*.aif;*.wma;*.flac|All files|*.*";

    public sealed class ImportException : Exception
    {
        public ImportException(string message) : base(message) { }
    }

    public static CustomSoundRecord Import(string sourcePath)
    {
        var displayName = Path.GetFileNameWithoutExtension(sourcePath);

        // Decode first: there is no point copying a file that cannot be played.
        float[] samples;
        try
        {
            samples = SoundEngine.ReadFile(sourcePath);
        }
        catch (Exception ex)
        {
            throw new ImportException($"{Path.GetFileName(sourcePath)} could not be decoded ({ex.Message}).");
        }

        if (samples.Length == 0)
            throw new ImportException($"{Path.GetFileName(sourcePath)} contains no audio.");

        var format = SoundEngine.CanonicalFormat;
        var (peak, rms) = Dsp.Measure(samples, format.Channels, format.SampleRate);
        if (peak <= 0.0005f)
            throw new ImportException($"{Path.GetFileName(sourcePath)} appears to be silent.");

        var destination = UniqueDestination(sourcePath);
        try
        {
            File.Copy(sourcePath, destination, overwrite: false);
        }
        catch (Exception ex)
        {
            throw new ImportException($"Could not copy {Path.GetFileName(sourcePath)} ({ex.Message}).");
        }

        return new CustomSoundRecord
        {
            Id = CustomSoundRecord.MakeId(),
            Name = string.IsNullOrWhiteSpace(displayName) ? "Imported Sound" : displayName,
            FileName = Path.GetFileName(destination),
            Duration = samples.Length / (double)(format.SampleRate * format.Channels),
            Gain = Dsp.LevelMatchedGain(peak, rms),
            ImportedAt = DateTime.UtcNow,
        };
    }

    public static void Delete(CustomSoundRecord record)
    {
        try
        {
            var path = Path.Combine(AppSettings.CustomSoundsDirectory, record.FileName);
            if (File.Exists(path)) File.Delete(path);
        }
        catch
        {
            // The record is dropped regardless; a stray file is harmless.
        }
    }

    private static string UniqueDestination(string sourcePath)
    {
        var directory = AppSettings.CustomSoundsDirectory;
        var extension = Path.GetExtension(sourcePath);
        if (string.IsNullOrEmpty(extension)) extension = ".wav";

        var stem = Path.GetFileNameWithoutExtension(sourcePath);
        foreach (var c in Path.GetInvalidFileNameChars()) stem = stem.Replace(c, '-');
        if (stem.Length == 0) stem = "sound";
        if (stem.Length > 60) stem = stem[..60];

        var candidate = Path.Combine(directory, stem + extension);
        var counter = 2;
        while (File.Exists(candidate))
            candidate = Path.Combine(directory, $"{stem}-{counter++}{extension}");

        return candidate;
    }
}
