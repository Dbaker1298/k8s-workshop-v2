// Web's own version, stamped in when the image is built (see the Dockerfile), so one
// image always reports one version. API and Worker report theirs over the wire; Web
// served the page, so it knows its own. A build outside Docker reports "dev".
export const webVersion: string = import.meta.env.VITE_VERSION ?? 'dev'
