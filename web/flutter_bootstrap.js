{{flutter_js}}
{{flutter_build_config}}

// O Flutter gera um identificador por compilação. A URL muda mesmo quando
// o navegador ainda considera válido o main.dart.js de uma versão anterior.
const buildVersion = {{flutter_service_worker_version}};
if (buildVersion) {
  for (const build of _flutter.buildConfig.builds) {
    if (build.compileTarget === 'dart2js' && build.mainJsPath) {
      build.mainJsPath += '?v=' + encodeURIComponent(buildVersion);
    }
  }
}

_flutter.loader.load({
  serviceWorkerSettings: buildVersion ? { serviceWorkerVersion: buildVersion } : undefined,
});
