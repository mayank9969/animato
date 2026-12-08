import { defineConfig } from 'vite';
export default defineConfig({
  server:{host:'0.0.0.0',allowedHosts:true},
  plugins:[{
    name:'video-download-header',
    configureServer(server){
      server.middlewares.use((req,res,next)=>{
        const path = req.url?.split('?')[0];
        const downloads = {
          '/downloads/balcony-storyboard-english.mp4': 'balcony-storyboard-english.mp4',
          '/downloads/balcony-storyboard-hinglish.mp4': 'balcony-storyboard-hinglish.mp4',
        };
        if (downloads[path]) {
          res.setHeader('Content-Disposition', `attachment; filename="${downloads[path]}"`);
        }
        next();
      });
    },
  }],
});
