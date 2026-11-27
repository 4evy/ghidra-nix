// Builds platform archives from pinned declarations, without importing a program
// @category Data Types

import com.google.gson.JsonParser;

import ghidra.app.script.GhidraScript;
import ghidra.app.util.cparser.C.CParserUtils;
import ghidra.program.model.data.*;
import ghidra.util.PlatformArchiveBuild;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

public class BuildDirectXArchive extends GhidraScript {
    // The flattened header is categorized by Ghidra under its basename
    private static final CategoryPath TYPES = new CategoryPath("/directx.h");
    private static final List<String> REQUIRED_DECLARATIONS =
            List.of(
                    "/directx.h/functions/D3D11CreateDevice",
                    "/directx.h/functions/D3D12CreateDevice",
                    "/directx.h/DXGI_SWAP_CHAIN_DESC");

    @Override
    public void run() throws Exception {
        String[] args = getScriptArgs();
        Path headers = Path.of(args[0]);
        Path output = Files.createDirectories(Path.of(args[1]));
        Path header = headers.resolve("directx/directx.h").toAbsolutePath();
        try (var metadata = PlatformArchiveBuild.open("export");
                var dx =
                        FileDataTypeManager.createFileArchive(
                                output.resolve("directx_64.gdt").toFile(),
                                "x86:LE:64:default",
                                "windows");
                var reader =
                        Files.newBufferedReader(headers.resolve("directx/directx-vtables.json"))) {
            try (var transaction = dx.openTransaction("Parse platform headers")) {
                transaction.abortOnClose();
                var result =
                        CParserUtils.parseHeaderFiles(
                                null,
                                new String[] {header.toString()},
                                new String[] {header.getParent().toString()},
                                new String[0],
                                dx,
                                monitor);
                monitor.checkCancelled();
                if (!result.successful()) {
                    throw new IllegalStateException(result.getFormattedParseMessage(null));
                }
                transaction.commit();
            }
            var interfaces =
                    JsonParser.parseReader(reader).getAsJsonObject().getAsJsonObject("interfaces");
            for (var entry : interfaces.entrySet()) {
                monitor.checkCancelled();
                DataType type = dx.getDataType(TYPES, entry.getKey() + "Vtbl");
                int expected =
                        entry.getValue().getAsJsonArray().size()
                                * dx.getDataOrganization().getPointerSize();
                if (type == null || type.getLength() != expected) {
                    throw new IllegalStateException("Incorrect COM vtable: " + entry.getKey());
                }
            }
            for (String path : REQUIRED_DECLARATIONS) {
                if (dx.getDataType(path) == null) {
                    throw new IllegalStateException("Missing platform declaration: " + path);
                }
            }
            dx.save();
            println("Verified " + interfaces.size() + " DirectX COM vtable layouts");
        }
        Files.createFile(output.resolve("complete"));
    }
}
