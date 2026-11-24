import {fileURLToPath} from 'node:url';
export default {allowedDevOrigins:['127.0.0.1'],turbopack:{root:fileURLToPath(new URL('.',import.meta.url))},poweredByHeader:false};

