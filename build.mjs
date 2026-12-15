import { mkdirSync, readFileSync, writeFileSync, renameSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';
import assert from 'node:assert/strict';

const op = process.argv[2];
assert(['build', 'baseline'].includes(op));
const version = op === 'baseline' ? '1.0.0' : '1.0.1';
const name = 'melkeydev-npm-build-demo-804155d3';
const repo = 'https://github.com/Melkeydev/npm-build-demo-804155d3';
const message = readFileSync('src/message.txt', 'utf8').trim();
mkdirSync('output');
mkdirSync('result');
const manifest = {
  name, version, description: 'Disposable npm build sample. Do not install as a dependency.',
  main: 'index.js', license: 'UNLICENSED', files: ['index.js'],
  repository: { type: 'git', url: 'git+' + repo + '.git' }
};
writeFileSync('output/index.js', 'module.exports = ' + JSON.stringify({message,version}) + ';\n');
writeFileSync('output/package.json', JSON.stringify(manifest, null, 2) + '\n');
const [pack] = JSON.parse(execFileSync('npm', ['pack','--ignore-scripts','--json'], {cwd:'output',encoding:'utf8'}));
assert.deepEqual(pack.files.map(f=>f.path).sort(), ['index.js','package.json']);
renameSync('output/'+pack.filename, 'result/sample.tgz');
const data=readFileSync('result/sample.tgz');
const sha512=createHash('sha512').update(data).digest('hex');
console.log({name,version,sha512,revision:process.env.GITHUB_SHA});
if (op==='build' && process.env.GITHUB_ACTIONS==='true') {
  assert.equal(process.env.GITHUB_REPOSITORY, 'Melkeydev/npm-build-demo-804155d3');
  const npm = createRequire(process.env.NPM_DIR + '/package.json');
  const {generateProvenance,verifyProvenance}=npm('./node_modules/libnpmpublish/lib/provenance.js');
  const subject = {name:npm('npm-package-arg').toPurl(name+'@'+version),digest:{sha512}};
  const signed=await generateProvenance([subject], {});
  writeFileSync('result/proof.json', JSON.stringify(signed));
  await verifyProvenance(subject, 'result/proof.json');
  console.log('Verified the signature and package digest for',subject.name);
}
