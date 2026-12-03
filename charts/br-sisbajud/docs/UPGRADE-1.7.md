# Helm Upgrade from v1.6.0 to v1.7.0

- The values schema refuses the key `topics` (the service now creates its own topics at boot): delete the whole `topics` block from your values.
- `brSisbajud.serveHealthPort` is ignored: the probes always use the health port 8099, so the key can stay or go.
- The render refuses an app image below `1.5.0-beta.1`, the first one that serves the health port: roll back the chart, not only the image.
