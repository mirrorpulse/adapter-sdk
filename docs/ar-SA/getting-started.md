# كيفية إنشاء مهايئ

[English](../getting-started.md) · [中文](../zh-CN/getting-started.md) · [Français](../fr-FR/getting-started.md) · [Español](../es-ES/getting-started.md) · [Русский](../ru-RU/getting-started.md) · [العربية](../ar-SA/getting-started.md)

يربط المهايئ مصدر تخزين بتطبيق MirrorPulse. أنشئ حزمة المثال من القالب وتحقق منها، ثم استبدل التخزين في الذاكرة تدريجيًا. تعرّف كل حزمة جذرًا واحدًا ويمكن إنشاء عدة عمليات نشر مستقلة منها.

## المتطلبات

ثبّت PowerShell 7 وحزمة .NET SDK المحددة في ملف `global.json` الخاص بالقالب. استخدم Windows 11 على x64 أو ARM64 لتشغيل العامل المطابق. يمكن بناء حزم Windows من macOS أو Linux. جهّز بيئة MirrorPulse منفصلة للاختبار ومصدر تخزين تتحكم فيه.

## بناء حزمة المثال

أنشئ مستودعًا من [قالب المهايئ](https://github.com/mirrorpulse/adapter-template) ثم استنسخه. شغّل `Build-Adapter.cmd` على Windows أو `./build-adapter.sh` على macOS أو Linux. يمكنك أيضًا تشغيل الأمر التالي من جذر المستودع.

```powershell
pwsh ./Build-Adapter.ps1 -Version 1.0.0-preview.1
```

يضع البرنامج حزمة `.mpadapter` لكلتا المعماريتين x64 وARM64 في `artifacts/release` ويوقّعها بمفتاح تطوير مؤقت. احتفظ بالحزمة وملف التوقيع معًا، واستخدم بيئة اختبار مهيأة للوثوق بهذا الناشر التجريبي.

## قراءة ملف تجريبي وكتابته

استنسخ المستودع في مجلد فارغ بمسار قصير. عند ظهور MSB3030 لملف runtimeconfig.json أعد المحاولة بمسار قصير وإصدار SDK المحدد. ثبّت PowerShell 7 وGitHub CLI على Windows. استخدم gh auth login لتنزيل أداة الاختبار العامة. بعد أول بناء نفّذ الأوامر من جذر القالب مع وجود حزمة واحدة فقط.

```powershell
$packages = @(Get-ChildItem artifacts/release -Recurse -Filter '*.mpadapter')
if ($packages.Count -ne 1) { throw 'Use a clean checkout with one package' }
$package = $packages[0].FullName
$key = [Security.Cryptography.RSA]::Create()
try {
    $key.ImportFromPem([IO.File]::ReadAllText("$package.public.pem"))
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($key.ExportSubjectPublicKeyInfo()))
} finally { $key.Dispose() }
Get-FileHash -LiteralPath $package -Algorithm SHA256 | Select-Object -ExpandProperty Hash
pwsh ./eng/verify-template-worker.ps1 -PackagePath $package
```

قارن البصمة الأولى ببصمة DER SubjectPublicKeyInfo من عملية البناء عبر قناة مستقلة موثوقة. تحدد الثانية الحزمة بأكملها. توقف عند أي اختلاف. يتغير المفتاح المؤقت عند كل بناء. الموقّع المتوقع هو MirrorPulse Dry Run. اختبر الحزمة الموقعة نفسها على المعماريتين.

افتح readme.txt في نشر مؤقت. اقرأ أول ستة بايتات (Memory) وعدّل نسخة واحفظها ثم افتحها وقارن البايتات. غيّر اسم النسخة واحذفها. اختبر العزل بنشر ثانٍ. تختفي التغييرات عند الخروج فاحتفظ ببياناتك الحقيقية في مكان آخر.

تتبّع الطلب من Program.cs إلى MemoryWorker.cs. ضع نقاط توقف في ListAsync وReadAsync ثم BeginUploadAsync وReceiveChunkAsync. الحد 2 MiB للملف و8 MiB للمصدر. تعالج MutateAsync النقل والحذف. اختبر مراجعة قديمة وإلغاء النقل. في التخزين الدائم احفظ التغيير ومعرف العملية وبصمة الطلب والمراجعة النهائية معًا. اقرأ الإيصال عند التكرار وارفض الطلب المتغيّر وأبلغ عن أي نتيجة غير مؤكدة.

[MemoryWorker.cs](https://github.com/mirrorpulse/adapter-sdk/blob/develop/samples/MirrorPulse.Adapter.SampleWorker/MemoryWorker.cs) · [Local](https://github.com/mirrorpulse/adapter-local) · [Worker v2](https://github.com/mirrorpulse/adapter-sdk/blob/develop/spec/worker-v2.md)

## تحديد هوية الحزمة وحقول الاتصال

- `eng/release-manifest.json`. حدد معرّفًا فريدًا للمهايئ والناشر ومفتاح الجذر ونطاق البروتوكول. أبقِ معرّف المهايئ ومفتاح الجذر ثابتين بعد النشر.
- `template/package/forms/config.xml`. صرّح بحقول الاتصال لكل نشر وحدد الحقول المطلوبة والاختيارية.
- `template/package/locales/`. ترجم العنوان والوصف والحقول والخيارات والنص البديل للصور. استخدم المفاتيح نفسها في جميع ملفات اللغات.
- `template/package/assets/logo.png`. أضف شعارًا محليًا وحدّث مساره في البيان إذا تغيّر.
- `samples/MirrorPulse.Adapter.SampleWorker/`. استبدل تنفيذ التخزين في الذاكرة واحتفظ بإدارة العمليات والرسائل التي توفرها حزمة التطوير.

راجع [إعداد الحزمة](../package-configuration.md) للاطلاع على أمثلة النماذج واللغات والتفويض. يعرض مضيف MirrorPulse النموذج ويحفظ نتائج التفويض. يتلقى العامل الإعدادات اللازمة ومراجع بيانات الاعتماد غير الشفافة.

## التحقق من القراءة والكتابة والاسترداد

ابدأ بسرد ملفات المجلد وقراءة حالتها وقراءة نطاق محدود من محتواها. استخدم مفتاح الجذر المحدد في الطلب، واحصر مؤشرات السرد في مجلدها. أبلغ عن تعارض إذا لم يطابق الإصدار شرط الكتابة. عند دعم الكتابة، اختبر إعادة المحاولة وإعادة تشغيل العامل باستخدام معرّف العملية نفسه. راجع [تنفيذ العامل](../implementing-a-worker.md).

## تثبيت نشر واحد وتشغيله

1. في الإعدادات اختر تثبيت المهايئ ثم الحزمة وملف ‎.public.pem الخاص بها. تحقق من المعرف والناشر والموقّع والغرض والبصمة قبل منح الثقة صراحة. أكّد التثبيت بشكل مستقل. ارفض الحزم غير الموقعة. استخدم الأمر التالي فقط لموقّع موثوق مسبقًا.

   ```powershell
   mp adapter install --package 'C:\path\to\your-adapter.mpadapter'
   ```

2. أنشئ نشرًا للحزمة واملأ الحقول المطلوبة واحفظها. إذا كان النشر معطّلًا، ففعّله.
3. تحقق من اتصال العامل وأن المجلد يعرض المصدر المحدد فقط. افتح ملفًا صغيرًا وقارن محتواه.
4. إذا كانت الكتابة مدعومة، عدّل ملف اختبار وتحقق من وصول التغيير إلى المصدر. أوقف المضيف وأعد فتحه وتحقق من الإعدادات ونطاق الجذر.

قبل النشر، اتبع [اختبار المهايئ ونشره](../test-and-publish.md) للتحقق من الحزمة الموقّعة الفعلية ومعماريتي Windows. تبقى أسماء واجهة البرمجة والحقول الآلية بالإنجليزية.

## التحقق من جلسة العامل

عند تشغيل العامل، اقرأ وسائط النشر بواسطة `AdapterWorkerProcessArguments`، واتصل عبر `AdapterNamedPipeClient`، واربط `AdapterControlChannel` بالمثيل والجلسة الحاليين. أرسل Hello واحتفظ بمعرّف الطلب. بعد استلام Ready المطابق، استدعِ `AdapterHandshake.ValidateReady` قبل اختيار البروتوكول. استخدم الإمكانات المتفق عليها فقط. اقرأ الجذر والإعدادات المصرح بها، ثم أرسل Connected بعد نجاح الاتصال. لا تتصل بالتخزين إذا كان الجذر معطّلًا.

استخدم قارئ إطارات واحدًا وأرسل كل إطار كاملًا بالتتابع. واصل قبول طلب الإلغاء المطابق أثناء الرفع. أغلق التدفقات وحرّر موارد النقل المؤقتة عند الإنهاء. أبقِ بيانات الاعتماد وأخطاء الخادم الأصلية خارج الردود والسجلات العادية.

## الاختبار والنشر

شغّل أمر التحقق التالي من مستودع القالب. أنشئ نشرين باستخدام مصدر اختباري وتحقّق من استقلال الإعدادات والحالة. اختبر المجلدات متعددة الصفحات والقراءة بالنطاق، وتأكد من رفض المراجعة القديمة أو الجذر الخاطئ أو مؤشر المتابعة غير الصالح. عند دعم الكتابة، اختبر انقطاع الرفع وفقد الرد. تحقّق من بقاء معرّف العملية ومن تحرير موارد النقل عند الإلغاء. إذا تعذّر إثبات النتيجة، أبلغ عنها صراحةً بوصفها غير معروفة.

```powershell
pwsh ./eng/verify.ps1
```

تعلن الحزمة جذرًا واحدًا وتحتوي على عاملي `win-x64` و`win-arm64` والأصول المحلية والإشعارات المطلوبة. اختبر الحزمة الموقّعة نفسها على المعماريتين تحت سياسة الثقة الخاصة بالإصدار. سجل التزام المصدر وبصمة SHA-256 للحزمة والنتائج الفعلية. ثبّت مفاتيح الجذر والحقول ومعرّفات الخيارات المنشورة. أي تغيير في الحزمة يحتاج إلى إصدار جديد.

استخدم هوية توقيع مستقرة واحمِ مدخلات PFX في بيئة CI محمية. انشر الحزمة والتوقيع والمفتاح العام والمجموع الاختباري. أعلن البصمة بشكل منفصل. ثبّت إصدارًا أعلى بالتوازي وانقل عملية نشر واحدة وافحص القراءة والكتابة قبل نقل البقية. عند الفشل أوقفها مؤقتًا وارجع إلى آخر إصدار موثوق ومتوافق. لا تستبدل الملفات المنشورة.

`MIRRORPULSE_ADAPTER_SIGNING_PFX_BASE64` · `MIRRORPULSE_ADAPTER_SIGNING_PFX_PASSWORD` · `pwsh ./Build-Adapter.ps1 -Version 1.0.0 -ReleaseSignature`

## SDK · Windows

```powershell
git clone -b develop https://github.com/mirrorpulse/adapter-sdk.git C:\SDK
Set-Location C:\SDK
dotnet restore MirrorPulse.Adapter.sln --locked-mode
dotnet build MirrorPulse.Adapter.sln -c Release --no-restore
dotnet run --project tests/MirrorPulse.Adapter.ContractTests -c Release --no-build
```

`Actual memory Worker process conformance passed.`
