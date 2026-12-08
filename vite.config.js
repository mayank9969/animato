import { defineConfig } from 'vite';
export default defineConfig({
  server:{host:'0.0.0.0',allowedHosts:true},
  plugins:[{
    name:'video-download-header',
    configureServer(server){
      server.middlewares.use((req,res,next)=>{
        if (req.url?.split('?')[0] === '/downloads/balcony-storyboard-english.mp4') {
          res.setHeader('Content-Disposition','attachment; filename="balcony-storyboard-english.mp4"');
        }
        next();
      });
    },
  }],
});
