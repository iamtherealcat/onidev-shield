using Onidev.Shield.Core.Tests;
using Onidev.Shield.Core.Tests.MiniTest;

if (Environment.GetEnvironmentVariable(FalscheEngine.RollenVariable) is { Length: > 0 } rolle)
{
    return FalscheEngine.Ausfuehren(rolle);
}

var filter = args
    .Select(a => a.Trim().Trim('"'))
    .Where(a => a.Length > 0
                && !a.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)
                && !a.EndsWith(".dll", StringComparison.OrdinalIgnoreCase))
    .ToArray();
return await TestLaeufer.AusfuehrenAsync(typeof(Program).Assembly, filter).ConfigureAwait(false);
