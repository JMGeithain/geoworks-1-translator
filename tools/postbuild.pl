#!/usr/bin/perl
# Post-build step for Translator (taken over from GeoLosung) (pcgeos-1-sdk-v2, ensemble12 backend):
#  * menus "Datei" and "Hilfe" (GenInteraction + GenTriggers) in the
#    interface block (res 3), built like the menus of the Notizblock
#  * application icon (moniker list + six bitmap resources), like Schnecke
#  * dialog "Info ueber Translator" like the BeispielApp 2.4: GenSummons with
#    a GenView of fixed size (the process draws name, version, logo, text)
#    and a reply bar with OK (state 0x80 closes, message 0x0C04; moniker
#    byte 0xFE = cancel button, so ESC triggers it; accelerator 0x0F1B)
# usage: postbuild.pl in.geo out.geo icon_dir width height [de|en] [info_w info_h]
use strict; use warnings;
use lib (($ENV{SDK} || "../pcgeos-1-sdk-v2") . "/tools/lib");
use PCGEOS::Geos1::Format qw(from_bytes);
use PCGEOS::Geos1::Writer qw(build_geode);
use PCGEOS::Ensemble12::Objects qw(object_block text_moniker SAME_BLOCK);
my ($in,$out,$dir,$w,$h,$lang,$iw,$ih)=@ARGV; die "usage\n" unless $h; $lang||='de'; my $EN=$lang eq 'en'; $iw||=260; $ih||=258;
sub slurp {open my $f,'<:raw',$_[0] or die "$_[0]: $!"; local $/; <$f>}
sub set16 {my ($r,$at,$v)=@_; substr($$r,$at,2)=pack('v',$v)}
sub base {my ($ord,%o)=@_; pack('v14',0x3000,$ord,0,8,0,0,@{$o{sibling}//[0,0]},@{$o{child}//[0,0]},$o{moniker}//0,$o{accel}//0,$o{hints}//0,$o{states}//0xc000)}
sub moniker {my ($text,$mn)=@_; pack('vvCC',1,0,0,$mn//0xff).$text."\0"}
my $g=from_bytes(slurp($in),$in);
my @res=map {{data=>$_->{data},flags=>$_->{flags},relocations=>[map {[$_->{info},$_->{extra},$_->{offset}]} @{$_->{relocations}}]}} @{$g->{resources}};
die "expected the 5 ensemble12 resources\n" unless @res==5;
# the app keeps its variables from DGROUP offset 0xA0 on: the method table
# (0x52 + 6 bytes per method) must end below that
my $nm=ord(substr($res[1]{data},0x46,1));
die "too many methods ($nm): method table would overlap the variables at 0xA0\n" if 0x52+6*$nm>0xA0;
my $title=$g->{long_name}; my $token=pack('H*',substr($g->{token_hex},0,8));

# ---- interface block (resource 3): primary, title, view as the SDK builds them ----
my ($primary_h,$title_h,$view_h,$app_h)=(0x24,0x26,0x28,0x24);
my $primary=base(88,sibling=>[$app_h|1,0x1004],child=>[$view_h,SAME_BLOCK],moniker=>$title_h)."\0" x 5;
set16(\$primary,0x1c,0x22); set16(\$primary,0x1e,0x80);
my $mkview=sub {my ($sib,$vw,$vh)=@_; $vw//=$w; $vh//=$h; my $v=base(75,sibling=>$sib); $v.="\0" x (71-length($v));
  my %f=(0x20=>1,0x24=>1,0x2a=>15,0x2e=>0x8000,0x32=>$vw,0x34=>$vh,0x36=>$vw,0x38=>$vh,0x3a=>10,0x3c=>10,0x3e=>20,0x40=>15,0x44=>0x1000);
  set16(\$v,$_,$f{$_}) for keys %f; substr($v,0x46,1)=pack('C',1); $v};
my $check=object_block(3,{$primary_h=>[$primary,3],$title_h=>[text_moniker($title),2],$view_h=>[$mkview->([$primary_h|1,SAME_BLOCK]),7]},6);
die "interface block differs from the SDK build - layout assumption broken\n" unless $check eq $res[3]{data};

# ---- menus "Datei" and "Hilfe" ----
# Datei: hint 0x4047 puts our group (directions, Treffer kopieren, Info) into the
# file menu that Motif builds (it adds Verlassen). Hilfe: own menu.
# GEOS 1 character set: 0xC8 = guillemet
my %chunks=($primary_h=>[$primary,3],$title_h=>[text_moniker($title),2]);
my ($fm,$fm_m,$fm_hints)=(0x2a,0x2c,0x2e);
my @items=$EN ? (["English \xc8 German",0x0c01],["German \xc8 English",0x0c00],['Copy results',0x0c05],["About $title",0x0c03])
             : (["Deutsch \xc8 Englisch",0x0c00],["Englisch \xc8 Deutsch",0x0c01],['Treffer kopieren',0x0c05],["Info \x9fber $title",0x0c03]);
my $hm=0x30+4*@items; my ($hm_m,$hm_hints,$ht,$ht_m)=($hm+2,$hm+4,$hm+6,$hm+8);
$chunks{$view_h}=[$mkview->([$fm,SAME_BLOCK]),7];
$chunks{$fm}=[base(80,sibling=>[$hm,SAME_BLOCK],child=>[0x30,SAME_BLOCK],hints=>$fm_hints).pack('C',2),3];
$chunks{$fm_m}=["\0",2]; $chunks{$fm_hints}=[pack('v8',0x4005,4,0x4047,4,0x4006,4,0x4007,4),2];
for my $i (0..$#items) {
  my ($label,$msg)=@{$items[$i]}; my $th=0x30+4*$i; my $mh=$th+2;
  my $sib=$i<$#items ? [$th+4,SAME_BLOCK] : [$fm|1,SAME_BLOCK];
  $chunks{$th}=[base(68,sibling=>$sib,moniker=>$mh,states=>0xc004).pack('vvv',0,0x1000,$msg),7];   # output = own process
  $chunks{$mh}=[moniker($label,0),2];
}
$chunks{$hm}=[base(80,sibling=>[0x82,SAME_BLOCK],child=>[$ht,SAME_BLOCK],moniker=>$hm_m,hints=>$hm_hints).pack('C',2),3];
$chunks{$hm_m}=[moniker($EN?'Help':'Hilfe',0),2]; $chunks{$hm_hints}=[pack('vv',0x4005,4),2];
# "Hilfe zu Translator": a dialog in the menu (opens by itself), built like
# the help of GeoZeit and "Nacht der Amateure": GenTextDisplay with formatted
# text (tools/gen_helptext.py), buttons Seite hoch / Seite runter (messages
# 0x226B/0x226C to the text) / Schliessen
my $vh=$hm+10;
my %H; my $c=$vh+2;
for my $k (qw(dlgh text texth txt crun cel prun pel bar barh up upm dn dnm cl clm)) { $H{$k}=$c; $c+=2; }
die "help chunks: cel/pel must be 0x56/0x5a for gen_helptext.py\n" unless $H{cel}==0x56 && $H{pel}==0x5a;
$chunks{$ht}=[base(80,sibling=>[$hm|1,SAME_BLOCK],child=>[$H{text},SAME_BLOCK],moniker=>$ht_m,hints=>$H{dlgh}).pack('C',0x42),3];
$chunks{$ht_m}=[moniker($EN?'Translator Help':'Hilfe zu Translator',0),2];
$chunks{$H{dlgh}}=[pack('v8',0x4041,0x10,0x10c7,0x1081,0,0,0x8300,0x8300),2];
$chunks{$H{text}}=[base(85,sibling=>[$H{bar},SAME_BLOCK],hints=>$H{texth}).pack('v10',$H{txt},$H{crun},$H{prun},0,0,0x00c2,0xffff,0,0x01c0,16).pack('CC',0x22,0xc2),3];
$chunks{$H{texth}}=[pack('v4',0x4200,8,0x600f,0),2];
$chunks{$H{$_}}=[slurp("out/help_$_.bin"),2] for qw(txt crun cel prun pel);
$chunks{$H{bar}}=[base(80,sibling=>[$ht|1,SAME_BLOCK],child=>[$H{up},SAME_BLOCK],hints=>$H{barh}).pack('C',0x82),3];
$chunks{$H{barh}}=[pack('vv',0x4042,4),2];
$chunks{$H{up}}=[base(68,sibling=>[$H{dn},SAME_BLOCK],moniker=>$H{upm}).pack('vvv',$H{text},SAME_BLOCK,0x226b),3];
$chunks{$H{upm}}=[moniker($EN?'Page Up':'Seite hoch',0xff),2];
$chunks{$H{dn}}=[base(68,sibling=>[$H{cl},SAME_BLOCK],moniker=>$H{dnm}).pack('vvv',$H{text},SAME_BLOCK,0x226c),3];
$chunks{$H{dnm}}=[moniker($EN?'Page Down':'Seite runter',0xff),2];
# ESC closes the help window (as in Net 1.3): moniker byte 0xFE marks the
# cancel button, plus the ESC accelerator 0x0F1B
$chunks{$H{cl}}=[base(68,sibling=>[$H{bar}|1,SAME_BLOCK],moniker=>$H{clm},accel=>0x0f1b,states=>0xc080).pack('vvv',0,0,0),3];
$chunks{$H{clm}}=[moniker($EN?'Close':"Schlie\xa7en",0xfe),2];
# view: grows with the window (hints 0x4015/0x4014 expand to the parent)
# start size of the view (the window wraps it, see the primary hint below):
# 480 x 360 - the tool bar and the input row fit; it grows with the window
my ($start_w,$start_h)=(480,360);
# scroll bar on the right only: vertical attributes 0x80 = scrollable (byte 0x31;
# GeoDraw has 0x80 in both bytes, horizontal and vertical); the process tells
# the view the document size (0x421F), scroll step 17 = one line of Bison 12
{ my $v=$chunks{$view_h}[0]; set16(\$v,0x32,$start_w); set16(\$v,0x34,$start_h); set16(\$v,0x36,10000); set16(\$v,0x38,10000); set16(\$v,0x18,$vh);
  set16(\$v,0x2e,0x8010);   # 0x0010: a click into the view takes the keyboard focus back (GeoManager 0xD010, GeoDraw 0xF830)
  set16(\$v,0x30,0x8000); set16(\$v,0x3a,17); set16(\$v,0x3c,17); $chunks{$view_h}[0]=$v; }
$chunks{$vh}=[pack('v4',0x4015,4,0x4014,4),2];
# ---- dialog "Info ueber Translator" (BeispielApp 2.4); D_DLG in the app = 0x6e ----
my %C; $c=$H{clm}+2;
for my $k (qw(grp dlg dlg_m dlg_h iview bar bar_h ok ok_m ok_h)) { $C{$k}=$c; $c+=2; }
die "info dialog must be chunk 0x6e (D_DLG in app/translat.nasm)\n" unless $C{grp}==0x6c && $C{dlg}==0x6e;
$chunks{$C{grp}}=[base(80,sibling=>[$primary_h|1,SAME_BLOCK],child=>[$C{dlg},SAME_BLOCK]).pack('C',0x0c),3];
$chunks{$C{dlg}}=[base(84,sibling=>[$C{grp}|1,SAME_BLOCK],child=>[$C{iview},SAME_BLOCK],moniker=>$C{dlg_m},hints=>$C{dlg_h}).pack('C12',0x62,(0)x10,0x80),3];
$chunks{$C{dlg_m}}=[moniker($EN?"About $title":"Info \x9fber $title",0xff),2];
$chunks{$C{dlg_h}}=[pack('v4',0x401d,4,0x402a,4),2];
$chunks{$C{iview}}=[$mkview->([$C{bar},SAME_BLOCK],$iw,$ih),7];
$chunks{$C{bar}}=[base(80,sibling=>[$C{dlg}|1,SAME_BLOCK],child=>[$C{ok},SAME_BLOCK],hints=>$C{bar_h}).pack('C',0x02),3];
$chunks{$C{bar_h}}=[pack('vv',0x4042,4),2];
$chunks{$C{ok}}=[base(68,sibling=>[$C{bar}|1,SAME_BLOCK],moniker=>$C{ok_m},accel=>0x0f1b,hints=>$C{ok_h},states=>0xc080).pack('vvv',0,0x1000,0x0c04),7];
$chunks{$C{ok_m}}=[moniker('OK',0xfe),2];   # 0xFE = cancel moniker: ESC triggers the button
$chunks{$C{ok_h}}=[pack('vv',0x4003,4),2];
# window size at the start: fitting the content (the view's 480 x 360), not the
# whole screen - window hint 0x4041 with 7,2 like in the Rechner and Schnecke
my $primary_hints=$C{ok_h}+2;
{ my $p=$chunks{$primary_h}[0]; set16(\$p,0x18,$primary_hints); $chunks{$primary_h}[0]=$p; }
$chunks{$primary_hints}=[pack('v2',0x4041,8).pack('v2',7,2),2];
# ---- a real GEOS tool bar (GenInteraction with GenTriggers, as in GeoZeit and
# Net) between the menus and the info group; the triggers send their message
# to the own process like the menu items. Short labels: the window stays
# 480 points wide ----
my ($tb,$tb_hints)=($primary_hints+2,$primary_hints+4);
die "tool bar must start at chunk 0x82 (help menu sibling)\n" unless $tb==0x82;
my @tools=$EN ? (["EN \xc8 DE",0x0c01],["DE \xc8 EN",0x0c00],['Clear',0x0c06],['Copy',0x0c05],['Info',0x0c03])
             : (["DE \xc8 EN",0x0c00],["EN \xc8 DE",0x0c01],["L\x9aschen",0x0c06],['Kopieren',0x0c05],['Info',0x0c03]);
my $t0=$tb_hints+2;
$chunks{$tb}=[base(80,sibling=>[0x6c,SAME_BLOCK],child=>[$t0,SAME_BLOCK],hints=>$tb_hints).pack('C',2),3];
$chunks{$tb_hints}=[pack('vv',0x402b,4),2];
for my $i (0..$#tools) {
  my ($label,$msg)=@{$tools[$i]}; my $th=$t0+4*$i; my $mh=$th+2;
  my $sib=$i<$#tools ? [$th+4,SAME_BLOCK] : [$tb|1,SAME_BLOCK];
  $chunks{$th}=[base(68,sibling=>$sib,moniker=>$mh,states=>0xc004).pack('vvv',0,0x1000,$msg),7];   # output = own process
  $chunks{$mh}=[moniker($label,0xff),2];
}
my $last=$t0+4*$#tools+2;
my $count=($last+2-0x20)/2; $count++ if $count%2;
$res[3]{data}=object_block(3,\%chunks,$count);
my @menu_items=(@items,1);

# ---- application block with icon moniker list (resource 4) ----
my $app=pack('v14',0x3000,71,0,8,0,0,0,0,0x24,0x1003,0x2a,0,0,0x4000);
$app.="\0" x (198-length($app));
set16(\$app,28,0x28); substr($app,30,4)=$token; substr($app,197,1)=pack('C',0x80);
my @types=([5,0x20c6],[6,0x20c1],[7,0x10c6],[8,0x10c1],[9,0x20e1],[10,0x10e1]);
my $list=pack('vvv',0x1081,0x26,0x4000); $list.=pack('vvv',$_->[1],0x22,0x1000|$_->[0]) for @types;
$res[4]{data}=object_block(4,{0x24=>[$app,3],0x26=>[text_moniker($title),2],0x28=>[pack('v4',0x24,0x1003,0,0),2],0x2a=>[$list,2]},6);
for my $t (@types) {
  my ($n)=@$t; my $b=object_block($n,{0x22=>[slurp("$dir/mon_$n.bin"),2]},2);
  substr($b,4,2)=pack('v',0xc000); push @res,{data=>$b,flags=>0x1c7a,relocations=>[[0x23,0,0]]};
}
my $new=build_geode(name=>$g->{name},extension=>$g->{extension},long_name=>$title,token=>$token,
  attributes=>$g->{attributes},file_type=>1,release=>$g->{release},protocol=>$g->{protocol},
  kernel_protocol=>$g->{kernel_protocol},udata_size=>$g->{udata_size},resources=>\@res,
  imports=>[(map {{name=>$_->{name},attributes=>$_->{attributes},protocol=>$_->{protocol}}} @{$g->{imports}})],
  process_class=>[1,0x40],application_object=>[4,0x24]);
open my $f,'>:raw',$out or die; print $f $new->{raw}; close $f;
printf "%s: %d bytes, %d resources, menu items %d\n",$out,length($new->{raw}),scalar @res,scalar @menu_items;
