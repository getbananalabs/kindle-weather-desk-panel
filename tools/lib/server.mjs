// The small web server the Kindle talks to. It asks for /version, hands over its log with PUT /log
// and downloads the package when its own build number is lower.
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { HOST, PORT, RECEIVED } from './project.mjs';

const LONGEST_LOG = 200_000;
const clock = () => new Date().toLocaleTimeString('en-GB');

// files: { '/version': text, ... }. onLog(build, log) returns { message, code } to finish, or nothing to go on.
// Ends the process: 0 = finished, 1 = the Kindle did not call in time, 2 = the server could not start.
export function serve({ files, minutes, greeting, onLog }) {
  const server = http.createServer((request, response) => {
    if (request.method === 'GET' && Object.hasOwn(files, request.url)) {
      console.log(clock(), 'sending', request.url);
      return response.end(files[request.url]);
    }
    if (request.method !== 'PUT' || !request.url.startsWith('/log')) {
      response.statusCode = 404;
      return response.end();
    }
    const chunks = [];
    let length = 0;
    request.on('data', chunk => {
      length += chunk.length;
      if (length > LONGEST_LOG) request.destroy();
      else chunks.push(chunk);
    });
    request.on('end', () => {
      response.end('ok');
      const log = Buffer.concat(chunks).toString('utf8');
      fs.mkdirSync(RECEIVED, { recursive: true });
      fs.writeFileSync(path.join(RECEIVED, 'log.txt'), log);
      const build = Number(log.match(/^version=(\d+)/)?.[1] ?? 0);
      console.log(clock(), 'the Kindle runs build', build);
      const result = onLog(build, log);
      if (result) finish(result.message, result.code);
    });
  });

  function finish(message, code) {
    console.log(message);
    server.close();
    setTimeout(() => process.exit(code), 300); // lets the last answer reach the Kindle
  }

  server.on('error', error => {
    console.error(error.code === 'EADDRINUSE' ? `Port ${PORT} is in use, another tool is probably running` : error.message);
    process.exit(2);
  });
  server.listen(PORT, HOST, () => console.log(`${greeting} on port ${PORT}, waiting ${minutes} min`));
  setTimeout(() => finish('The Kindle did not call in time', 1), minutes * 60_000);
}
