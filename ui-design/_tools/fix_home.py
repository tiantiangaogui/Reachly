import re

A = "../../assets/"

MAYA = A + "AB6AXuC7AOWDLMal0BcBDeu2gzmrVVAdMASHFqc_qaDKPWLl-d5b3df00.jpg"
LIAM = A + "AB6AXuDfNLTnPxZvMz6NbzuIZi3k41-4C-UoqnJc0kT_uaKz-9d754931.jpg"
CHLOE = A + "AB6AXuC8vuxDO87SnKwcXhxOJf4XUdftsV_OnbbL_lGqa08O-c18ca236.jpg"

NEW = """<!-- Header -->
<header class="w-full px-5 pt-2 pb-3 bg-background">
<div class="flex justify-between items-start">
<div class="flex flex-col">
<span class="font-label-lg text-label-lg text-on-surface-variant">Good evening</span>
<h1 class="font-headline-lg text-headline-lg text-on-surface mt-0.5">Maya &#128075;</h1>
</div>
<div class="flex items-center gap-2 mt-1">
<div class="flex items-center gap-1 px-2.5 py-1 rounded-full" style="background:linear-gradient(90deg,#FFB35C,#FF7A45)">
<span class="material-symbols-outlined text-[14px] text-white" style="font-variation-settings:'FILL' 1;">local_fire_department</span>
<span class="font-label-lg text-label-lg text-white">12</span>
<span class="font-label-sm text-label-sm text-white/90">&middot; 1.5&times;</span>
</div>
<div class="px-2.5 py-1 rounded-full bg-surface-container-lowest border border-outline-variant">
<span class="font-label-lg text-label-lg text-on-surface-variant">Lv 8</span>
</div>
</div>
</div>
</header>
<!-- Main Content -->
<main class="flex-1 px-5 pt-1 space-y-4">
<!-- 主任务卡 -->
<div class="bg-surface-container-lowest rounded-[20px] p-5 ambient-card">
<div class="flex items-center justify-between">
<span class="font-label-sm text-label-sm tracking-wider text-on-surface-variant">TODAY'S QUEST</span>
<span class="font-label-sm text-label-sm text-tertiary">&#43;1.5&times; streak</span>
</div>
<h2 class="font-headline-sm text-headline-sm text-on-surface mt-2">Call Maya for 10 minutes</h2>
<p class="font-label-lg text-label-lg text-on-surface-variant mt-1">A quick catch-up counts &mdash; no agenda needed</p>
<div class="mt-4">
<div class="h-1.5 rounded-full bg-surface-container-high overflow-hidden">
<div class="h-full rounded-full bg-primary" style="width:60%"></div>
</div>
<div class="flex justify-between mt-1.5">
<span class="font-label-sm text-label-sm text-on-surface-variant">6 / 10 min</span>
<span class="font-label-sm text-label-sm text-on-surface-variant">4 min left</span>
</div>
</div>
<div class="flex items-center gap-2 mt-4">
<span class="px-2.5 py-1 rounded-full bg-primary-fixed font-label-sm text-label-sm text-on-primary-fixed">&#43;80 Ember</span>
<span class="px-2.5 py-1 rounded-full bg-secondary-container font-label-sm text-label-sm text-on-secondary-container">&#43;120 XP</span>
</div>
<button class="w-full h-[52px] mt-4 rounded-[26px] bg-primary text-on-primary font-title-md text-title-md flex items-center justify-center gap-2">
<span class="material-symbols-outlined text-[20px]" style="font-variation-settings:'FILL' 1;">videocam</span>
Call now
</button>
</div>
<!-- 副任务 -->
<div class="bg-surface-container-lowest rounded-[16px] p-4 ambient-card flex items-center gap-3">
<div class="w-9 h-9 rounded-full bg-secondary-container flex items-center justify-center shrink-0">
<span class="material-symbols-outlined text-[18px] text-on-surface-variant">photo_camera</span>
</div>
<div class="flex-1 min-w-0">
<h3 class="font-title-md text-title-md text-on-surface truncate">Send Maya a photo from today</h3>
<p class="font-label-sm text-label-sm text-on-surface-variant mt-0.5">&#43;30 Ember &middot; &#43;40 XP</p>
</div>
<span class="material-symbols-outlined text-[20px] text-on-surface-variant">chevron_right</span>
</div>
<div class="bg-surface-container-lowest rounded-[16px] p-4 ambient-card flex items-center gap-3">
<div class="w-9 h-9 rounded-full bg-secondary-container flex items-center justify-center shrink-0">
<span class="material-symbols-outlined text-[18px] text-on-surface-variant">mic</span>
</div>
<div class="flex-1 min-w-0">
<h3 class="font-title-md text-title-md text-on-surface truncate">Leave a 30-second voice note</h3>
<p class="font-label-sm text-label-sm text-on-surface-variant mt-0.5">&#43;25 Ember &middot; &#43;35 XP</p>
</div>
<span class="material-symbols-outlined text-[20px] text-on-surface-variant">chevron_right</span>
</div>
<!-- 想聊的人 -->
<section class="space-y-2.5">
<div class="flex justify-between items-center">
<h2 class="font-headline-sm text-headline-sm text-on-surface">Friends to call</h2>
<a class="font-label-lg text-label-lg text-primary" href="#">See all</a>
</div>
<div class="bg-surface-container-lowest rounded-[16px] p-3.5 ambient-card flex items-center gap-3">
<div class="relative shrink-0">
<img alt="Maya Lin" class="w-12 h-12 rounded-full object-cover" src="__MAYA__"/>
<span class="absolute bottom-0 right-0 w-3 h-3 rounded-full ring-2 ring-surface-container-lowest" style="background-color:#7BA05B"></span>
</div>
<div class="flex-1 min-w-0">
<div class="flex items-center gap-1.5">
<h3 class="font-title-md text-title-md text-on-surface truncate">Maya Lin</h3>
<span class="px-1.5 py-0.5 rounded-full font-label-sm text-label-sm" style="background:#E4EDDD;color:#7BA05B">Close</span>
</div>
<p class="font-label-sm text-label-sm text-on-surface-variant mt-0.5">Free now &middot; last call 3 days ago</p>
</div>
<button class="w-10 h-10 rounded-full bg-primary flex items-center justify-center shrink-0" aria-label="Call Maya Lin">
<span class="material-symbols-outlined text-[18px] text-white" style="font-variation-settings:'FILL' 1;">videocam</span>
</button>
</div>
<div class="bg-surface-container-lowest rounded-[16px] p-3.5 ambient-card flex items-center gap-3">
<div class="relative shrink-0">
<img alt="Liam Vance" class="w-12 h-12 rounded-full object-cover" src="__LIAM__"/>
<span class="absolute bottom-0 right-0 w-3 h-3 rounded-full ring-2 ring-surface-container-lowest" style="background-color:#F5A623"></span>
</div>
<div class="flex-1 min-w-0">
<div class="flex items-center gap-1.5">
<h3 class="font-title-md text-title-md text-on-surface truncate">Liam Vance</h3>
<span class="px-1.5 py-0.5 rounded-full font-label-sm text-label-sm" style="background:#FFE3D4;color:#E85A1F">Friend</span>
</div>
<p class="font-label-sm text-label-sm text-on-surface-variant mt-0.5">Busy until 8pm &middot; last call 12 days ago</p>
</div>
<button class="w-10 h-10 rounded-full bg-primary flex items-center justify-center shrink-0" aria-label="Call Liam Vance">
<span class="material-symbols-outlined text-[18px] text-white" style="font-variation-settings:'FILL' 1;">videocam</span>
</button>
</div>
</section>
<!-- 私信降为单行入口 -->
<a class="flex items-center gap-3 px-4 py-3 rounded-[16px] bg-surface-container-low border border-outline-variant" href="#">
<span class="material-symbols-outlined text-[18px] text-on-surface-variant">chat_bubble</span>
<span class="font-label-lg text-label-lg text-on-surface flex-1">2 new messages</span>
<span class="material-symbols-outlined text-[18px] text-on-surface-variant">chevron_right</span>
</a>
</main>"""

path = "screens/01-home/screen-01.html"
s = open(path, encoding="utf-8").read()
NEW = NEW.replace("__MAYA__", MAYA).replace("__LIAM__", LIAM)

start = s.index("<!-- TopAppBar Header -->")
end = s.index("</main>") + len("</main>")
s = s[:start] + NEW + s[end:]
open(path, "w", encoding="utf-8").write(s)
print("home main rebuilt")
