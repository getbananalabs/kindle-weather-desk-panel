// Paths shared by the tools. Everything personal lives in the folder private, which git ignores.
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
export const PANEL = process.env.PANEL_SOURCE || path.join(ROOT, 'kindle/weatherpanel');
export const PRIVATE = process.env.PANEL_PRIVATE || path.join(ROOT, 'private');

export const PRIVATE_KEY = path.join(PRIVATE, 'update-private.pem');
export const PUBLIC_KEY = path.join(PRIVATE, 'update.pem');
export const KINDLE_CONFIG = path.join(PRIVATE, 'config.txt');
export const RECEIVED = path.join(PRIVATE, 'received');
export const LAST_BUILD = path.join(PRIVATE, 'last-build.json');

export const PORT = Number(process.env.PORT || 8377);
export const HOST = process.env.HOST || '0.0.0.0';
