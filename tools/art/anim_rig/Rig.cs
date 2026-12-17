using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;

public class Rig {
    // Rectangles in cell coordinates. Leg pivot is the hip, arm pivot the shoulder.
    class Fit {
        public string name;
        public int row, collar, hip, legWidth, spread, seatCut;
        public Rectangle torso, arm, typing, watch, drink;
        public Fit(string id,int r,int neck,int waist,int width,int gap,int seat,
                   Rectangle body, Rectangle sleeve, Rectangle keys, Rectangle wrist, Rectangle cup) {
            name=id; row=r; collar=neck; hip=waist; legWidth=width; spread=gap; seatCut=seat;
            torso=body; arm=sleeve; typing=keys; watch=wrist; drink=cup;
        }
    }
    static Rectangle R(int x,int y,int w,int h){return new Rectangle(x,y,w,h);}
    static Fit[] batch = {
        new Fit("body1",0,52,72,14,4,94,R(38,44,21,32),R(34,48,13,39),R(31,69,38,22),R(34,48,30,24),R(32,57,36,30)),
        new Fit("body2",1,51,77,28,5,92,R(23,42,52,47),R(18,47,23,43),R(16,66,53,25),R(19,46,48,30),R(18,59,50,32)),
        new Fit("body3",2,51,79,18,3,90,R(27,44,42,45),R(32,48,12,36),R(29,69,39,21),R(33,47,30,22),R(30,59,36,30)),
        new Fit("body4",3,49,67,16,3,91,R(37,43,19,27),R(34,46,11,39),R(32,67,38,22),R(34,46,29,23),R(32,58,34,31))
    };
    Fit fit;
    Bitmap original, cell, torso, leg, arm, watch, keys, cup;
    Color[] cloth=new Color[256], scarf=new Color[256];

    // Learn both fabric ramps from corresponding opaque pixels in the original sheets.
    void Palette(Bitmap blue) {
        long[,] sums=new long[512,4];
        for(int y=38;y<113;y++) for(int x=0;x<blue.Width;x++){
            Color a=blue.GetPixel(x,y), b=original.GetPixel(x,y);
            if(a.A<240 || a.B<a.R+12) continue;
            int k=a.G+(a.G>a.B-12?256:0);
            sums[k,0]+=b.R; sums[k,1]+=b.G; sums[k,2]+=b.B; sums[k,3]++;
        }
        for(int k=0;k<512;k++){
            int best=-1;
            for(int j=k/256*256;j<k/256*256+256;j++)
                if(sums[j,3]>=3 && (best<0 || Math.Abs(j-k)<Math.Abs(best-k))) best=j;
            long n=sums[best,3];
            (k<256?cloth:scarf)[k%256]=Color.FromArgb((int)(sums[best,0]/n),(int)(sums[best,1]/n),(int)(sums[best,2]/n));
        }
    }
    static Rectangle Bounds(Bitmap src,int threshold){
        int l=src.Width,t=src.Height,r=-1,b=-1;
        for(int y=0;y<src.Height;y++)for(int x=0;x<src.Width;x++)
            if(src.GetPixel(x,y).A>threshold){l=Math.Min(x,l);r=Math.Max(x,r);t=Math.Min(y,t);b=Math.Max(y,b);}
        return Rectangle.FromLTRB(l,t,r+1,b+1);
    }
    Bitmap Part(Bitmap src,Rectangle area,bool sleeve){
        using(var region=src.Clone(area,PixelFormat.Format32bppArgb)){
            var part=region.Clone(Bounds(region,28),PixelFormat.Format32bppArgb);
            for(int y=0;y<part.Height;y++)for(int x=0;x<part.Width;x++){
                Color a=part.GetPixel(x,y);
                if(a.A<12) part.SetPixel(x,y,Color.Transparent);
                else if(a.B>a.R+14 && a.B>a.G+9)
                    part.SetPixel(x,y,Color.FromArgb(a.A,cloth[Math.Min(255,a.G+(sleeve?10:0))]));
            }
            return part;
        }
    }
    void Draw(Bitmap src,Rectangle dst,float angle=0){
        using(var g=Graphics.FromImage(cell)){
            g.InterpolationMode=InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode=PixelOffsetMode.Half;
            g.TranslateTransform(dst.X+dst.Width*.4f,dst.Y+5);
            g.RotateTransform(angle);
            g.DrawImage(src,new RectangleF(-dst.Width*.4f,-5,dst.Width,dst.Height),
                new RectangleF(0,0,src.Width,src.Height),GraphicsUnit.Pixel);
        }
    }
    void Slice(Bitmap src,int x,int top,int end,int dx,int dy){
        using(var g=Graphics.FromImage(cell))
            g.DrawImage(src,R(dx,top+dy,96,end-top),R(x,top,96,end-top),GraphicsUnit.Pixel);
    }
    void Step(int phase,bool near,int bob){
        // Opposed legs, with the trailing foot lifted through recovery.
        int[] angles={-24,-13,0,13,24,18,6,-12};
        int[] lift={0,0,0,0,0,5,8,4};
        int w=fit.legWidth;
        int x=48+(near?-1:1)*fit.spread/2-(int)(w*.4);
        int y=fit.hip+bob;
        int angle=angles[phase];
        using(var layer=new Bitmap(96,160)){
            var dest=cell; cell=layer;
            int height=125-y-lift[phase];
            int bend=new int[]{0,0,0,0,0,28,39,21}[phase];
            if(bend==0) Draw(leg,R(x,y,w,height),angle);
            else {
                // Overlap the two crops at the knee to keep the trouser seam closed.
                using(var g=Graphics.FromImage(cell)){
                    g.InterpolationMode=InterpolationMode.HighQualityBicubic;
                    g.PixelOffsetMode=PixelOffsetMode.Half;
                    g.TranslateTransform(x+w*.4f,y);
                    g.RotateTransform(angle-bend*.5f);
                    g.DrawImage(leg,new RectangleF(-w*.4f,0,w,height*.62f),
                        new RectangleF(0,0,leg.Width,leg.Height*.62f),GraphicsUnit.Pixel);
                    g.TranslateTransform(0,height*.5f);
                    g.RotateTransform(bend);
                    g.DrawImage(leg,new RectangleF(-w*.4f,-height*.1f,w,height*.6f),
                        new RectangleF(0,leg.Height*.4f,leg.Width,leg.Height*.6f),GraphicsUnit.Pixel);
                }
            }
            cell=dest;
            int bottom=Bounds(layer,0).Bottom;
            using(var g=Graphics.FromImage(cell))
                g.DrawImageUnscaled(layer,0,124-bottom-lift[phase]);
        }
    }
    void Stand(int i){
        int bob=new int[]{0,2,0,-1}[i%4];
        int swing=new int[]{-35,-22,0,22,35,22,0,-22}[i%8];
        if(i==10){bob=1;swing=0;}

        if(fit.row==1)swing=swing*3/4;
        var a=fit.arm; a.Y+=bob;
        var far=a; far.X=96-a.Right;
        far.X-=fit.row==1?5:3; far.Y+=2; far.Height-=3;
        Draw(arm,far,swing);
        if(i<8){Step((i+4)%8,false,bob);Step(i,true,bob);}
        else if(fit.row==3){Draw(leg,R(44,67,15,57));Draw(leg,R(36,67,15,57));}
        else Slice(original,0,fit.row==1?90:fit.torso.Bottom-5,124,0,0);
        var body=fit.torso; body.Y+=bob;
        if(i==10 && fit.row==1)body.Height+=4;
        Draw(torso,body);
        if(i==10)Draw(watch,fit.watch,-17);
        else Draw(arm,a,-swing);
        if(i==10) Head(8,1);
        else Slice(original,0,0,fit.collar,0,bob);
    }
    void Head(float tilt,int offset){
        using(var g=Graphics.FromImage(cell)){
            g.InterpolationMode=InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode=PixelOffsetMode.Half;
            g.TranslateTransform(48,40+offset);
            g.RotateTransform(tilt);
            g.DrawImage(original,R(-48,-40,96,fit.collar),R(0,0,96,fit.collar),GraphicsUnit.Pixel);
        }
    }
    void Sit(int i){
        bool typing=i<14;
        var k=fit.typing;
        if(typing){
            var far=k; far.X+=fit.row==1?15:12; far.Y+=2; far.Height-=i==12?4:1;
            Draw(keys,far);
        }
        Slice(original,96,fit.seatCut,124,0,0);
        var body=fit.torso;
        body.X-=4; body.Y+=21; body.Height=fit.seatCut-body.Y+6;
        Draw(torso,body);
        Slice(original,96,0,fit.collar+21,0,0);
        if(typing){k.Height-=i==13?3:0;Draw(keys,k);}
        else {
            var mug=fit.drink;
            if(i==15){mug.Y+=8; mug.X+=2;}
            Draw(cup,mug,i==14?-5:14);
        }
    }
    void Pilot(Bitmap pilot,int i){
        Slice(pilot,i*96,0,128,0,0);
        for(int y=39;y<115;y++)for(int x=0;x<96;x++){
            Color c=cell.GetPixel(x,y);
            if(c.A>0 && c.B>c.R+10)
                cell.SetPixel(x,y,Color.FromArgb(c.A,(c.G>c.B-12?scarf:cloth)[c.G]));
        }
    }
    void Render(string folder,Bitmap parts,Bitmap pilot,int cw,Graphics proof,int row){
        string prefix=Path.Combine(folder,"char_"+fit.name+"_cw");
        string suffix="_sheet_96x128.png";
        int n=fit.row;
        using(original=new Bitmap(prefix+cw+suffix))
        using(var blue=new Bitmap(prefix+"1"+suffix))
        using(var sheet=new Bitmap(1536,128)){
            Palette(blue);

            int y=0,h=325;
            arm=Part(parts,R(0,y,300,h),true);
            watch=Part(parts,R(310,y,305,h),true);
            keys=Part(parts,R(620,y,315,h),true);
            cup=Part(parts,R(940,y,314,h),true);
            if(n==0)torso=Part(parts,R(300,608,120,140),false);
            else torso=Part(parts,R(0,330,620,418),false);
            leg=n==0?Part(parts,R(65,330,80,230),false):Part(parts,R(620,330,634,418),false);
            using(var g=Graphics.FromImage(sheet))
            for(int i=0;i<16;i++)using(cell=new Bitmap(96,128)){
                if(n==0 && (i<12 || i>=14))Pilot(pilot,i);
                else if(i>=12)Sit(i);
                else if(i==11){Slice(original,0,fit.collar-4,124,0,0);Head(-5,0);}
                else if(i==8 || i==9){
                    Slice(original,0,0,70,i-9,i-9);
                    Slice(original,0,69,124,0,0);
                }else Stand(i);
                var box=Bounds(cell,0);
                if(box.Left<=0 || box.Right>=96 || box.Top<=0 || box.Bottom!=124 ||
                   (i<12 && Math.Abs(box.Height-112)>2))
                    throw new InvalidDataException(String.Format("{0} cw{1} frame {2} {3}",fit.name,cw,i,box));
                g.DrawImageUnscaled(cell,i*96,0);
            }
            string output=prefix+cw+"_anim"+suffix;
            sheet.Save(output,ImageFormat.Png);
            using(var saved=new Bitmap(output))if(saved.Width!=1536 || saved.Height!=128)throw new InvalidDataException(output);
            proof.DrawImageUnscaled(sheet,0,row*128);
            foreach(var part in new[]{arm,watch,keys,cup,torso,leg})part.Dispose();
        }
    }
    public static void Build(string dir){
        string root=Path.GetFullPath(Path.Combine(dir,"../../.."));
        string folder=Path.Combine(root,"assets/sprites/glossy/people");
        using(var pilot=new Bitmap(Path.Combine(folder,"char_body1_cw1_anim_sheet_96x128.png")))
        using(var proof=new Bitmap(1536,(batch.Length*3-1)*128)){
            using(var g=Graphics.FromImage(proof)){
                g.Clear(Color.Gray);
                int row=0;
                for(int cw=1;cw<=3;cw++)foreach(var f in batch)
                    if(cw!=1 || f.row!=0)using(var parts=new Bitmap(Path.Combine(dir,"parts/fit"+(f.row+1)+".png")))
                        new Rig{fit=f}.Render(folder,parts,pilot,cw,g,row++);
            }
            proof.Save(Path.Combine(root,"production/qa/evidence/anim_batch1_check.png"),ImageFormat.Png);
        }
    }
}
