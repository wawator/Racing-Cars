// Allège un modèle 3D (GLB) pour le téléphone en gardant ses couleurs.
//   node alleger.mjs entree.glb sortie.glb 14000 1024
// Demande : npm i @gltf-transform/core @gltf-transform/extensions @gltf-transform/functions meshoptimizer sharp
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { weld, simplify, textureCompress, dedup, prune, normals } from '@gltf-transform/functions';
import { MeshoptSimplifier } from 'meshoptimizer';
import sharp from 'sharp';

const [src, dst, tris = '14000', size = '1024'] = process.argv.slice(2);
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
const doc = await io.read(src);
const count = () => doc.getRoot().listMeshes().flatMap(m => m.listPrimitives())
  .reduce((n, p) => n + (p.getIndices() ? p.getIndices().getCount() : p.getAttribute('POSITION').getCount()) / 3, 0);
const before = count();
await MeshoptSimplifier.ready;
await doc.transform(dedup(), weld(),
  simplify({ simplifier: MeshoptSimplifier, ratio: Math.min(1, tris / before), error: 0.02 }));
await doc.transform(prune(), textureCompress({ encoder: sharp, targetFormat: 'jpeg', resize: [+size, +size], quality: 90 }));
await io.write(dst, doc);
for (const t of doc.getRoot().listTextures()) console.log('texture', t.getName(), t.getSize(), t.getMimeType());
console.log(`triangles : ${before} -> ${count()}`);
