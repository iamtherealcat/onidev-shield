using Onidev.Shield.Assistent.Tests.MiniTest;

var filter = args
    .Select(a => a.Trim().Trim('"'))
    .Where(a => a.Length > 0
                && !a.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)
                && !a.EndsWith(".dll", StringComparison.OrdinalIgnoreCase))
    .ToArray();
return await TestLaeufer.AusfuehrenAsync(typeof(Program).Assembly, filter).ConfigureAwait(false);
