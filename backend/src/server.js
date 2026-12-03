import { createServer } from './service.js';

const port = Number(process.env.PORT ?? 3000);
const server = createServer();
server.listen(port, () => console.log(`TentBook API listening on ${port}`));
