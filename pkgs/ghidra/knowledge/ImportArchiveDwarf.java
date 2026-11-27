// Imports debug types without running unrelated executable-code analyzers
// @category Data Types

import ghidra.app.plugin.core.analysis.DWARFAnalyzer;
import ghidra.app.script.GhidraScript;
import ghidra.app.util.importer.MessageLog;
import ghidra.program.model.listing.Program;
import ghidra.util.PlatformArchiveBuild;

public class ImportArchiveDwarf extends GhidraScript {
    @Override
    public void run() throws Exception {
        try (var metadata = PlatformArchiveBuild.open("dwarf")) {
            var analyzer = new DWARFAnalyzer();
            var options = currentProgram.getOptions(Program.ANALYSIS_PROPERTIES);
            analyzer.registerOptions(options, currentProgram);
            analyzer.optionsChanged(options, currentProgram);
            var log = new MessageLog();
            if (!analyzer.added(currentProgram, currentProgram.getMemory(), monitor, log)) {
                throw new IllegalStateException("DWARF import failed: " + log);
            }
        }
    }
}
