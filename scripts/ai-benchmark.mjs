#!/usr/bin/env node
// End-to-end synthetic CV benchmark against the local service APIs.
// Creates/reuses 4 benchmark recruiters, 11 jobs, 100 synthetic candidate accounts/CVs,
// scans all 1,100 CV/job pairs through the authenticated candidate CV API, and writes score/gold reports.
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..');
const OUT = path.join(ROOT, 'services', 'cv-ml-service', 'evaluation', 'generated');
const IDENTITY_BASE = process.env.IDENTITY_BASE_URL || 'http://localhost:8082/api/v1';
const RECRUITMENT_BASE = process.env.RECRUITMENT_BASE_URL || 'http://localhost:8090/api/v1';
const CANDIDATE_BASE = process.env.CANDIDATE_AI_BASE_URL || 'http://localhost:8091/api/v1';
const PASSWORD = 'Benchmark@SmartRecruit2026';
const DOMAIN = 'benchmark.smartrecruit.test';
const CONCURRENCY = Math.max(1, Math.min(8, Number(process.env.BENCHMARK_CONCURRENCY || 4)));

for (const line of (await fs.readFile(path.join(ROOT, '.env'), 'utf8')).split(/\r?\n/)) {
  const m = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$/);
  if (m && !process.env[m[1]]) process.env[m[1]] = m[2].replace(/^(["'])(.*)\1$/, '$2');
}
if (!process.env.ADMIN_EMAIL || !process.env.ADMIN_PASSWORD) throw new Error('ADMIN_EMAIL/PASSWORD must be set in local .env');

const ROLE_FAMILIES = [
  { key:'backend_java', owner:'sarah', title:'[AI Benchmark] Backend Java Engineer', years:4, education:'Bachelor degree in Computer Science', skills:['Java','Spring Boot','SQL','PostgreSQL','Docker','Kafka','REST API','Git','CI/CD'], adjacent:['Full Stack Developer','QA Automation Engineer'], description:'Build and operate Java and Spring Boot backend services. Core requirements: Java, Spring Boot, SQL, PostgreSQL, Docker, Kafka, REST API, Git. Four or more years of backend experience preferred. A Computer Science degree is useful.' },
  { key:'frontend', owner:'karim', title:'[AI Benchmark] Frontend Engineer', years:2, education:'Bachelor degree in Software Engineering', skills:['Angular','TypeScript','JavaScript','HTML','CSS','RxJS','REST API','Accessibility','Git'], adjacent:['Full Stack Developer','Product Designer'], description:'Build accessible web interfaces with Angular, TypeScript, JavaScript, HTML and CSS. Use RxJS, consume REST APIs, and collaborate on usability and accessibility. Two or more years preferred.' },
  { key:'data_analyst', owner:'karim', title:'[AI Benchmark] Data Analyst', years:2, education:'Bachelor degree in Statistics or Data Science', skills:['SQL','Python','Pandas','Power BI','Excel','Data Analysis','Statistics','Tableau'], adjacent:['Healthcare Data Scientist','Warehouse Operations Lead'], description:'Analyze business data and deliver dashboards. Core requirements: SQL, Python, Pandas, Power BI, Excel, statistics and clear data analysis. Two or more years preferred; a quantitative degree is useful.' },
  { key:'devops', owner:'sarah', title:'[AI Benchmark] Cloud DevOps Engineer', years:4, education:'Bachelor degree in Computer Engineering', skills:['AWS','Docker','Kubernetes','Terraform','Linux','CI/CD','Git','Prometheus','Grafana'], adjacent:['Backend Java Engineer','Full Stack Developer'], description:'Provision reliable cloud infrastructure with AWS, Docker, Kubernetes and Terraform. Maintain Linux services, CI/CD pipelines, Prometheus and Grafana. Four or more years preferred; cloud certifications are relevant.' },
  { key:'mobile', owner:'youssef', title:'[AI Benchmark] Flutter Mobile Engineer', years:2, education:'Bachelor degree in Computer Science', skills:['Flutter','Dart','Firebase','REST API','Android','iOS','Git','CI/CD'], adjacent:['Frontend Engineer','Full Stack Developer'], description:'Ship Android and iOS apps using Flutter and Dart. Integrate Firebase and REST APIs and maintain mobile CI/CD. Two or more years preferred.' },
  { key:'qa', owner:'youssef', title:'[AI Benchmark] QA Automation Engineer', years:2, education:'Bachelor degree in Software Engineering', skills:['Selenium','Cypress','Postman','API Testing','Java','CI/CD','Agile','Git'], adjacent:['Backend Java Engineer','Frontend Engineer'], description:'Design automated quality checks with Selenium, Cypress and Postman. Test APIs, use Java where useful, and work with CI/CD and Agile teams. Two or more years preferred.' },
  { key:'product_design', owner:'amira', title:'[AI Benchmark] Product Designer', years:3, education:'Bachelor degree in Design or Human-Computer Interaction', skills:['Figma','UX Research','Prototyping','Design Systems','User Testing','Accessibility','Communication'], adjacent:['Frontend Engineer','Full Stack Developer'], description:'Research user needs and design product flows in Figma. Build prototypes and design systems, run usability tests, and collaborate with engineering on accessible interfaces. Three or more years preferred.' },
  { key:'customer_support', owner:'karim', title:'[AI Benchmark] Bilingual Customer Support Specialist', years:1, education:'Diploma or Bachelor degree', skills:['Customer Support','Communication','French','English','Zendesk','Documentation','Training','Problem Solving'], adjacent:['Warehouse Operations Lead','Compliance Officer'], description:'Support customers in French and English, resolve tickets in Zendesk, write clear documentation and help users learn the product. One or more years preferred.' },
  { key:'operations', owner:'amira', title:'[AI Benchmark] Warehouse Operations Lead', years:4, education:'Bachelor degree in Logistics or Business', skills:['Logistics','Inventory','WMS','Excel','Team Leadership','Reporting','Optimization','Communication'], adjacent:['Data Analyst','Customer Support Specialist'], description:'Lead warehouse operations and improve inventory accuracy, picking routes and service levels. Use WMS and Excel, report KPIs, and coach a team. Four or more years preferred.' },
  { key:'compliance', owner:'sarah', title:'[AI Benchmark] Compliance and AML Officer', years:3, education:'Bachelor degree in Law, Finance, or Business', skills:['Compliance','AML','Auditing','Risk Management','Regulatory','KYC','Documentation','Communication'], adjacent:['Data Analyst','Customer Support Specialist'], description:'Maintain AML and KYC controls, interpret regulatory requirements, document policies, assess risk and support internal audits. Three or more years preferred; compliance certification is a plus.' },
  { key:'full_stack', owner:'amira', title:'[AI Benchmark] Full Stack Developer', years:3, education:'Bachelor degree in Computer Science', skills:['JavaScript','TypeScript','React','Node.js','Angular','PostgreSQL','Docker','REST API','Git'], adjacent:['Frontend Engineer','Backend Java Engineer'], description:'Build full stack product features with JavaScript or TypeScript, React or Angular, Node.js, PostgreSQL, Docker and REST APIs. Three or more years preferred.' }
];

const FIRST = ['Amal','Sami','Meriem','Fares','Nour','Yassine','Rim','Anis','Ines','Hedi','Lina','Malek','Sarra','Zied','Dorra','Tarek','Maya','Omar','Yosra','Bassem'];
const LAST = ['Ben Salem','Gharbi','Khelifi','Mansour','Trabelsi','Jaziri','Saidi','Rekik','Ayari','Karray','Hamdi','Chaabane','Toumi','Ferchichi','Bouazizi','Haddad','Jebali','Khaldi','Ben Amor','Dridi'];
const YEARS = [0,1,2,3,4,5,7,9,12,15];
const EDUCATIONS = ['Vocational Diploma in Information Systems','Bachelor degree in Computer Science','Master degree in Data Science','Engineering degree in Software Engineering','Bachelor degree in Business Administration','Master degree in Information Technology','Associate degree in Applied Computing','Bachelor degree in Statistics','Professional diploma with industry certifications','PhD in Computer Engineering'];
const LANGS = [['Arabic','French'],['Arabic','French','English'],['Arabic','English'],['French','English'],['Arabic','French','English','German']];
const CERTS = [[],['AWS Certified Cloud Practitioner'],['Professional Scrum Master'],['ISTQB Foundation'],['Google Data Analytics Certificate'],['Cisco CCNA'],['Certified Kubernetes Administrator'],['Microsoft Power BI Data Analyst'],['AML/KYC Compliance Certificate'],['ITIL Foundation']];
const PROJECTS = [
  ['Payment reconciliation service','reduced manual reconciliation by 28%'],['Accessible clinic portal','improved task completion in usability sessions'],
  ['Regional sales dashboard','cut weekly reporting time by 6 hours'],['Cloud migration','reduced deployment time from hours to minutes'],
  ['Mobile field app','supported offline workflows for 400 users'],['Regression test suite','covered critical checkout and account flows'],
  ['Dispatcher design system','reduced repeated interface patterns across products'],['Customer help center','improved first-contact resolution through clearer guides'],
  ['Warehouse slotting review','improved pick-path efficiency by 16%'],['AML monitoring review','documented control gaps and remediation steps']
];

const digits = n => String(n).padStart(3, '0');
const emailFor = n => `candidate${digits(n)}@${DOMAIN}`;
const candidateFor = n => {
  const index = n - 1;
  const familyIndex = Math.floor(index * ROLE_FAMILIES.length / 100);
  const family = ROLE_FAMILIES[familyIndex];
  const variant = index - Math.ceil(familyIndex * 100 / ROLE_FAMILIES.length);
  const years = YEARS[variant];
  const degree = EDUCATIONS[(variant + familyIndex) % EDUCATIONS.length];
  const languages = LANGS[(variant + familyIndex) % LANGS.length];
  const certs = CERTS[(variant + familyIndex) % CERTS.length];
  const coverage = 0.45 + 0.06 * variant;
  const coreCount = Math.max(1, Math.ceil(family.skills.length * coverage));
  const skills = family.skills.slice(0, coreCount);
  const adj = family.adjacent[variant % family.adjacent.length];
  const adjacentFamily = ROLE_FAMILIES.find(x => x.title.includes(adj) || x.key === adj);
  if (adjacentFamily && variant % 3 === 0) skills.push(...adjacentFamily.skills.slice(0, 2));
  const project = PROJECTS[(variant + familyIndex) % PROJECTS.length];
  const first = FIRST[(n*7 + variant) % FIRST.length];
  const last = LAST[(n*11 + familyIndex) % LAST.length];
  const language = variant % 3 === 1 ? 'French-first' : variant % 3 === 2 ? 'English-first' : 'French and English';
  const lines = [
    `${first} ${last}`, `${family.title.replace('[AI Benchmark] ','')} | Tunis, Tunisia | ${emailFor(n)} | Languages: ${languages.join(', ')}`,
    '', 'PROFILE', `${language} ${family.key.replaceAll('_',' ')} professional with ${years} years of experience delivering measurable work across ${skills.slice(0,3).join(', ')}. Seeking a role where evidence and outcomes matter.`,
    '', 'PROFESSIONAL EXPERIENCE',
    years === 0 ? '2025–2026 | Practicum / Academic Projects | Tunis' : `${2026-years}–2026 | ${family.key.replaceAll('_',' ')} ${years >= 7 ? 'Lead' : years >= 3 ? 'Specialist' : 'Associate'} | Northstar Labs (fictional)`,
    `- Delivered ${project[0]}; ${project[1]}.`,
    `- Applied ${skills.slice(0,4).join(', ')} to documented project requirements, review and handover.`,
    `- Worked with a ${variant%2 ? 'cross-functional product and operations group' : 'small engineering and business team'}; recorded outcomes and lessons learned.`,
    years >= 4 ? `${2023-years}–${2026-years} | Earlier ${family.key.replaceAll('_',' ')} role | Atlas Services (fictional)` : '',
    years >= 4 ? `- Supported ${project[0]} and improved delivery consistency with ${skills.slice(0,2).join(' and ')}.` : '',
    '', 'SELECTED PROJECTS', `- ${project[0]}: ${project[1]}. Tools and methods: ${skills.slice(0,5).join(', ')}.`,
    `- ${PROJECTS[(variant+3)%PROJECTS.length][0]}: collaborated on scope, implementation, quality checks and a short written summary.`,
    '', 'EDUCATION', `${degree} | Institut National (fictional) | ${2026-Math.min(years+2,8)}`,
    variant%2 ? 'Relevant coursework: databases, statistics, project methods, professional communication.' : 'Continuing learning: role-specific methods, technical documentation and responsible data handling.',
    '', 'CERTIFICATIONS', certs.length ? certs.join('; ') : 'No professional certification listed.',
    '', 'SKILLS', [...new Set(skills)].join(', '),
    '', 'ADDITIONAL', `Work samples: ${family.key.replaceAll('_','-')}-${digits(n)}. Preferred work: ${variant%2?'hybrid':'on-site or hybrid'}. References available on request.`
  ].filter(Boolean);
  return { number:n, id:`BENCH-${digits(n)}`, email:emailFor(n), fullName:`${first} ${last}`, family:family.key, variant, years, education:degree, languages, certifications:certs, skills:[...new Set(skills)], roleCoverage:coverage, expectedFamily:family.key, cvText:lines.join('\n'), lines };
};

function pdfFromLines(lines) {
  const esc=s=>s.replace(/\\/g,'\\\\').replace(/\(/g,'\\(').replace(/\)/g,'\\)').replace(/[^\x20-\x7e]/g,'?');
  const content=['BT','/F1 9 Tf']; let y=790;
  for (const line of lines.slice(0,42)) { content.push(`1 0 0 1 45 ${y} Tm`,`(${esc(line)}) Tj`); y-=17; }
  content.push('ET'); const stream=content.join('\n');
  const objs=['<< /Type /Catalog /Pages 2 0 R >>','<< /Type /Pages /Kids [3 0 R] /Count 1 >>','<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 842] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',`<< /Length ${Buffer.byteLength(stream)} >>\nstream\n${stream}\nendstream`,'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'];
  let pdf='%PDF-1.4\n'; const offsets=[]; objs.forEach((o,i)=>{offsets.push(Buffer.byteLength(pdf));pdf+=`${i+1} 0 obj\n${o}\nendobj\n`;});
  const xref=Buffer.byteLength(pdf); pdf+=`xref\n0 ${objs.length+1}\n0000000000 65535 f \n`+offsets.map(o=>`${String(o).padStart(10,'0')} 00000 n \n`).join(''); pdf+=`trailer\n<< /Size ${objs.length+1} /Root 1 0 R >>\nstartxref\n${xref}\n%%EOF\n`; return Buffer.from(pdf,'latin1');
}

async function api(method, endpoint, {token,json,form,raw,contentType}={}) {
  const headers={}; if(token)headers.Authorization=`Bearer ${token}`; let body;
  if(json!==undefined){headers['Content-Type']='application/json';body=JSON.stringify(json);}
  if(raw){headers['Content-Type']=contentType;body=raw;}
  if(form){body=form;}
  let response;
  for(let attempt=0;attempt<4;attempt++){
    const base=endpoint.startsWith('/candidate/')?CANDIDATE_BASE:
      endpoint.startsWith('/recruiter/')?RECRUITMENT_BASE:IDENTITY_BASE;
    try{response=await fetch(base+endpoint,{method,headers,body});if(response.status>=500&&attempt<3){await new Promise(r=>setTimeout(r,700*(attempt+1)));continue;}break;}
    catch(e){if(attempt===3)throw e;await new Promise(r=>setTimeout(r,500*(attempt+1)));}
  }
  const txt=await response.text();let data=txt;try{data=txt?JSON.parse(txt):null;}catch{}
  if(!response.ok)throw new Error(`${method} ${endpoint} -> ${response.status}: ${typeof data==='string'?data:JSON.stringify(data)}`);
  return data;
}
async function login(email,password){return (await api('POST','/auth/login',{json:{email,password}})).accessToken;}
async function pool(items,limit,fn){let next=0;const workers=Array.from({length:Math.min(limit,items.length)},async()=>{while(true){const i=next++;if(i>=items.length)return;await fn(items[i],i);}});await Promise.all(workers);}
function csvCell(value){const s=String(value??'');return /[",\n\r]/.test(s)?`"${s.replaceAll('"','""')}"`:s;}
function writeCsv(filename,rows){const keys=Object.keys(rows[0]||{});return fs.writeFile(filename,[keys.join(','),...rows.map(r=>keys.map(k=>csvCell(r[k])).join(','))].join('\n')+'\n','utf8');}

async function ensureJobs() {
  const users=['sarah','karim','amira','youssef']; const sessions={};
  const admin=await login(process.env.ADMIN_EMAIL,process.env.ADMIN_PASSWORD);
  let registered=await api('GET','/admin/users',{token:admin});
  for(const [i,key] of users.entries()){
    const email=`recruiter-${key}@${DOMAIN}`;
    if(!registered.some(u=>u.email===email)){
      const form=new FormData();
      form.append('registration',new Blob([JSON.stringify({email,password:PASSWORD,fullName:`Benchmark Recruiter ${key}`,city:'Tunis',country:'Tunisia'})],{type:'application/json'}));
      form.append('employmentProof',new Blob([pdfFromLines(['Fictional employment proof',`Synthetic benchmark recruiter ${key}`])],{type:'application/pdf'}),`benchmark-${key}.pdf`);
      await api('POST','/auth/register/recruiter',{form});
      registered=await api('GET','/admin/users',{token:admin});
    }
    const user=registered.find(u=>u.email===email);
    if(user&&user.status!=='ACTIVE')await api('POST',`/admin/users/${user.id}/approve`,{token:admin});
    sessions[key]=await login(email,PASSWORD);
  }
  const businesses={};
  for(const key of users){
    const result=await api('GET','/recruiter/businesses',{token:sessions[key]});
    businesses[key]=result[0]||await api('POST','/recruiter/businesses',{token:sessions[key],json:{name:`AI Benchmark ${key}`,industry:'Synthetic evaluation',city:'Tunis',country:'Tunisia',description:'Fictional company for local AI evaluation.'}});
  }
  const byOwner={};
  for(const key of users){const result=await api('GET','/recruiter/jobs?size=200',{token:sessions[key]});byOwner[key]=result.content||result;}
  const jobs=[];
  for(const role of ROLE_FAMILIES){
    const description=`${role.description}\nRequired skills: ${role.skills.join(', ')}.`;
    const prior=byOwner[role.owner].find(j=>j.title===role.title&&j.status!=='DELETED');
    const job=prior
      ? (prior.description===description?prior:await api('PATCH',`/recruiter/jobs/${prior.id}`,{token:sessions[role.owner],json:{description}}))
      : await api('POST','/recruiter/jobs',{token:sessions[role.owner],json:{businessId:businesses[role.owner].id,title:role.title,description,location:'Tunis / Hybrid',contractType:'FULL_TIME'}});
    jobs.push({...job,benchmarkFamily:role.key,requiredSkills:role.skills,requiredYears:role.years,requiredEducation:role.education});
  }
  return jobs;
}

function goldEstimate(candidate,job) {
  const overlap=candidate.skills.filter(s=>job.requiredSkills.includes(s));
  const coverage=overlap.length/job.requiredSkills.length;
  const sameFamily=candidate.family===job.benchmarkFamily;
  const adjacent=ROLE_FAMILIES.find(x=>x.key===candidate.family)?.adjacent.some(a=>job.title.includes(a.replace(' Engineer','').replace(' Developer','')))||false;
  const transfer=(sameFamily?1:adjacent?0.45:0.08);
  const experience=candidate.years===0?(job.requiredYears===0?1:0.25):Math.min(1,candidate.years/job.requiredYears);
  const edu=/degree|diploma|phd|engineering/i.test(candidate.education)?1:0.4;
  const relevantCert=candidate.certifications.length?0.7:0.2;
  const estimate=Math.round(Math.max(0,Math.min(100,65*coverage+15*transfer+10*experience+5*edu+5*relevantCert)));
  const grade=estimate>=72?3:estimate>=50?2:estimate>=28?1:0;
  return {expectedScore:estimate,expectedGrade:grade,skillCoverage:Number(coverage.toFixed(3)),overlapSkills:overlap.join('; '),sameFamily,adjacentFamily:adjacent};
}

async function main(){
  await fs.mkdir(path.join(OUT,'cvs'),{recursive:true});
  const candidates=Array.from({length:100},(_,i)=>candidateFor(i+1));
  for(const c of candidates)await fs.writeFile(path.join(OUT,'cvs',`cv-${digits(c.number)}.txt`),c.cvText,'utf8');
  const profiles=candidates.map(c=>({number:c.number,candidateId:c.id,email:c.email,fullName:c.fullName,family:c.family,variant:c.variant,years:c.years,education:c.education,languages:c.languages.join('; '),certifications:c.certifications.join('; '),skills:c.skills.join('; ')}));
  await fs.writeFile(path.join(OUT,'synthetic-profiles.json'),JSON.stringify(profiles,null,2));
  await writeCsv(path.join(OUT,'synthetic-profiles.csv'),profiles);
  const benchmarkJobs=ROLE_FAMILIES.map(role=>({...role,description:`${role.description}\nRequired skills: ${role.skills.join(', ')}.`}));
  await fs.writeFile(path.join(OUT,'job-definitions.json'),JSON.stringify(benchmarkJobs,null,2));
  console.log('Generated 100 fictional CV source files with varied role families, experience, education, languages and certifications.');
  if(process.argv.includes('--generate-only')){console.log(`Generation only complete: ${path.join(OUT,'cvs')}`);return;}

  console.log('Seeding benchmark jobs using 4 demo recruiters...');
  const jobs=await ensureJobs();
  await fs.writeFile(path.join(OUT,'jobs.json'),JSON.stringify(jobs,null,2));
  console.log(`Ready: ${jobs.length} benchmark jobs.`);
  if(process.argv.includes('--sync-jobs-only')){console.log('Job sync complete; candidate records and scans were left intact.');return;}

  console.log('Creating/reusing 100 synthetic candidates and uploading 100 generated CV PDFs...');
  const users=[];
  for(const c of candidates){
    await api('POST','/auth/register/candidate',{json:{email:c.email,password:PASSWORD,fullName:c.fullName,city:'Tunis',country:'Tunisia',phone:'+216 00 000 000'}}).catch(e=>{if(!String(e.message).includes('409'))throw e;});
    const token=await login(c.email,PASSWORD);
    const existing=await api('GET','/candidate/cvs',{token});
    let cv=(existing||[]).find(x=>x.status==='ACTIVE');
    if(!cv){const form=new FormData();form.append('file',new Blob([pdfFromLines(c.lines)],{type:'application/pdf'}),`benchmark-${digits(c.number)}.pdf`);cv=await api('POST','/candidate/cvs',{token,form});}
    c.cvId=cv.id;c.token=token;users.push({number:c.number,email:c.email,fullName:c.fullName,family:c.family,years:c.years,education:c.education,languages:c.languages.join('; '),certifications:c.certifications.join('; '),skills:c.skills.join('; '),cvId:cv.id});
    if(c.number%10===0)console.log(`  candidates and CV uploads: ${c.number}/100`);
  }
  await fs.writeFile(path.join(OUT,'candidates.json'),JSON.stringify(users,null,2));
  await writeCsv(path.join(OUT,'candidates.csv'),users);

  console.log(`Scoring ${candidates.length*jobs.length} CV/job pairs through /candidate/cvs/{id}/ats-scan (concurrency ${CONCURRENCY})...`);
  const rows=[];let completed=0;const tasks=[];
  for(const c of candidates)for(const j of jobs)tasks.push({c,j});
  await pool(tasks,CONCURRENCY,async({c,j})=>{
    const result=await api('POST',`/candidate/cvs/${c.cvId}/ats-scan`,{token:c.token,json:{jobDescription:`${j.title}\n${j.description}`}});
    const gold=goldEstimate(c,j);
    rows.push({candidateId:c.id,candidateEmail:c.email,candidateFamily:c.family,candidateYears:c.years,jobId:j.id,jobTitle:j.title,jobFamily:j.benchmarkFamily,expectedScore:gold.expectedScore,expectedGrade:gold.expectedGrade,skillCoverageExpected:gold.skillCoverage,expectedOverlap:gold.overlapSkills,modelScore:Number(result.score),textSimilarityScore:result.textSimilarityScore,skillCoverageScore:result.skillCoverageScore,scoringMode:result.scoringMode,provider:result.provider,modelMatched:(result.matchedKeywords||[]).join('; '),modelMissing:(result.missingKeywords||[]).join('; '),fallbackUsed:result.fallbackUsed});
    completed++;if(completed%25===0){await writeCsv(path.join(OUT,'score-matrix.partial.csv'),rows);console.log(`  scored pairs: ${completed}/${tasks.length}`);}
  });
  rows.sort((a,b)=>a.candidateId.localeCompare(b.candidateId)||a.jobFamily.localeCompare(b.jobFamily));
  await writeCsv(path.join(OUT,'score-matrix.csv'),rows);
  await fs.rm(path.join(OUT,'score-matrix.partial.csv'),{force:true});
  await writeCsv(path.join(OUT,'gold-estimates.csv'),rows.map(r=>({candidateId:r.candidateId,candidateFamily:r.candidateFamily,jobId:r.jobId,jobFamily:r.jobFamily,expectedScore:r.expectedScore,expectedGrade:r.expectedGrade,skillCoverageExpected:r.skillCoverageExpected,expectedOverlap:r.expectedOverlap})));
  const report=summarize(rows);
  await fs.writeFile(path.join(OUT,'summary.json'),JSON.stringify(report,null,2));
  await fs.writeFile(path.join(OUT,'summary.md'),renderReport(report),'utf8');
  console.log(`Complete: ${rows.length} evaluated pairs.`);
  console.log(`MAE vs synthetic rubric estimate: ${report.overall.mae}; rank correlation: ${report.overall.spearman}; top-job accuracy: ${report.overall.topJobAccuracy}`);
  console.log(`Report: ${path.join(OUT,'summary.md')}`);
}

function summarize(rows){
  const mae=rows.reduce((s,r)=>s+Math.abs(r.modelScore-r.expectedScore),0)/rows.length;
  const groups=new Map();for(const r of rows){const list=groups.get(r.candidateId)||[];list.push(r);groups.set(r.candidateId,list);}
  const topHits=[];const rankCorrelations=[];
  for(const list of groups.values()){
    const gold=[...list].sort((a,b)=>b.expectedScore-a.expectedScore);const model=[...list].sort((a,b)=>b.modelScore-a.modelScore);
    topHits.push(model[0].jobFamily===gold[0].jobFamily?1:0);
    rankCorrelations.push(spearman(list.map(r=>r.expectedScore),list.map(r=>r.modelScore)));
  }
  const byFamily={};for(const family of ROLE_FAMILIES){const items=rows.filter(r=>r.jobFamily===family.key);byFamily[family.key]={pairs:items.length,mae:Number((items.reduce((s,r)=>s+Math.abs(r.modelScore-r.expectedScore),0)/items.length).toFixed(2)),averageModel:Number((items.reduce((s,r)=>s+r.modelScore,0)/items.length).toFixed(2)),averageExpected:Number((items.reduce((s,r)=>s+r.expectedScore,0)/items.length).toFixed(2)),fallbackPairs:items.filter(r=>r.fallbackUsed).length};}
  const errorRows=rows.map(r=>({...r,absoluteError:Math.abs(r.modelScore-r.expectedScore)})).sort((a,b)=>b.absoluteError-a.absoluteError);
  const modelGrade=r=>r.modelScore>=72?3:r.modelScore>=50?2:r.modelScore>=28?1:0;
  const confusion=Array.from({length:4},()=>Array(4).fill(0));for(const r of rows)confusion[r.expectedGrade][modelGrade(r)]++;
  return {syntheticBenchmark:true,notHiringOutcomeValidation:true,candidates:groups.size,jobs:ROLE_FAMILIES.length,pairs:rows.length,concurrency:CONCURRENCY,overall:{mae:Number(mae.toFixed(2)),meanModelScore:Number((rows.reduce((s,r)=>s+r.modelScore,0)/rows.length).toFixed(2)),meanExpectedScore:Number((rows.reduce((s,r)=>s+r.expectedScore,0)/rows.length).toFixed(2)),spearman:Number((rankCorrelations.reduce((s,x)=>s+x,0)/rankCorrelations.length).toFixed(3)),topJobAccuracy:Number((topHits.reduce((a,b)=>a+b,0)/topHits.length).toFixed(3)),gradeAgreement:Number((rows.filter(r=>modelGrade(r)===r.expectedGrade).length/rows.length).toFixed(3)),fallbackPairs:rows.filter(r=>r.fallbackUsed).length},byJobFamily:byFamily,gradeConfusionExpectedRowsModelColumns:confusion,largestScoreGaps:errorRows.slice(0,20).map(r=>({candidateId:r.candidateId,candidateFamily:r.candidateFamily,jobFamily:r.jobFamily,expectedScore:r.expectedScore,modelScore:r.modelScore,absoluteError:r.absoluteError,matched:r.modelMatched,missing:r.modelMissing}))};
}
function spearman(a,b){const rank=x=>{const order=x.map((v,i)=>({v,i})).sort((p,q)=>p.v-q.v);const r=Array(x.length);for(let i=0;i<order.length;){let e=i+1;while(e<order.length&&order[e].v===order[i].v)e++;const m=(i+e-1)/2+1;for(let k=i;k<e;k++)r[order[k].i]=m;i=e;}return r;};const x=rank(a),y=rank(b),mx=x.reduce((s,z)=>s+z,0)/x.length,my=y.reduce((s,z)=>s+z,0)/y.length;let num=0,dx=0,dy=0;for(let i=0;i<x.length;i++){num+=(x[i]-mx)*(y[i]-my);dx+=(x[i]-mx)**2;dy+=(y[i]-my)**2;}return dx&&dy?num/Math.sqrt(dx*dy):0;}
function renderReport(r){const table=Object.entries(r.byJobFamily).map(([k,v])=>`| ${k} | ${v.pairs} | ${v.averageModel} | ${v.averageExpected} | ${v.mae} | ${v.fallbackPairs} |`).join('\n');return ['# Synthetic CV matching benchmark','','Generated fictional data and rubric estimates only; this is not validation of hiring outcomes or job performance.','',`- Candidates: ${r.candidates}`,`- Benchmark jobs: ${r.jobs}`,`- CV/job pairs: ${r.pairs}`,`- MAE vs synthetic rubric: ${r.overall.mae}`,`- Mean per-candidate rank correlation: ${r.overall.spearman}`,`- Top-job agreement: ${r.overall.topJobAccuracy}`,`- Score-band agreement: ${r.overall.gradeAgreement}`,`- Heuristic fallbacks: ${r.overall.fallbackPairs}`,'','| Role family | Pairs | Mean model | Mean expected | MAE | Fallback pairs |','| --- | ---: | ---: | ---: | ---: | ---: |',table,'','See summary.json and score-matrix.csv for detailed evidence.',''].join('\n');}

main().catch(e=>{console.error(`Benchmark failed: ${e.stack||e}`);process.exit(1);});
