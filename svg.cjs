const path = require('path');
const { Resvg } = require('@resvg/resvg-js');
const F = (p) => path.join(__dirname, '../../node_modules/@expo-google-fonts', p);
const fontFiles = [F('fredoka/700Bold/Fredoka_700Bold.ttf'), F('fredoka/600SemiBold/Fredoka_600SemiBold.ttf'), F('fredoka/500Medium/Fredoka_500Medium.ttf'), F('fredoka/400Regular/Fredoka_400Regular.ttf'), F('nunito/700Bold/Nunito_700Bold.ttf'), F('nunito/800ExtraBold/Nunito_800ExtraBold.ttf'), F('nunito/600SemiBold/Nunito_600SemiBold.ttf')];
function svgPng(svg, width) {
  const r = new Resvg(svg, { fitTo: width ? { mode: 'width', value: width } : { mode: 'original' }, font: { fontFiles, loadSystemFonts: false, defaultFontFamily: 'Fredoka' } });
  return r.render().asPng();
}
const dataUri = (buf, mime = 'image/png') => `data:${mime};base64,${buf.toString('base64')}`;
const PAL = {
  ink: '#0d3a44', teal: '#1b7a83', tealDeep: '#12646e', tealDark: '#0c3f4a', cream: '#f4e7c5', creamLight: '#fff6dc', orange: '#ff7a1a', orangeDark: '#d95a00', mint: '#8ef2c8', mintDeep: '#2fb88a',
  amber: '#ffb320', amberDeep: '#c97a00', brass: '#c99a3f', brassLight: '#e6bf68', green: '#3fd16d', greenDeep: '#1f9a4c', wood: '#a8723c', woodDark: '#7a4d28', stone: '#8f958d', moss: '#62a04a',
};
const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
module.exports = { svgPng, dataUri, PAL, esc };
