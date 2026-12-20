use lib '.';
use inc::Module::Install;

RTx     'RT-Extension-PlayAttachmentMedia';
license 'gpl_2';
repository 'https://github.com/bestpractical/rt-extension-playattachmentmedia';

requires_rt '6.0.4';
rt_too_new '6.2.0';

sign;
WriteAll;
