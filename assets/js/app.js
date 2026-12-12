import {createClient} from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/+esm';
// Only the project URL and the anon/publishable key belong here. NEVER the service_role key.
const SUPABASE_URL='https://burxrlaacnxupxotmoyb.supabase.co', SUPABASE_ANON_KEY='sb_publishable_mP4XKn9piEkUxa4G-u9IoQ_hNajXuNv';
export const sb=createClient(SUPABASE_URL,SUPABASE_ANON_KEY);
export const $=(s,r=document)=>r.querySelector(s);
export const h=(t,a={},...c)=>{const e=document.createElement(t);Object.assign(e,a);e.append(...c);return e};
export const fail=(el,e)=>{el.replaceChildren(h('p',{className:'err',textContent:'Error: '+(e.message||e)}))};
export async function me(){const{data:{user}}=await sb.auth.getUser();if(!user)return null;
 const{data}=await sb.from('profiles').select('*').eq('id',user.id).single();return data}
// UX guard only. Real protection is RLS in supabase/schema.sql.
export async function guard(roles){const p=await me();
 if(!p){location.href='/login.html';return null}
 if(p.role==='pending'){location.href='/login.html?pending=1';return null}
 if(!roles.includes(p.role)){document.body.replaceChildren(h('p',{className:'msg',textContent:'You do not have access to this page.'}));return null}
 return p}
export async function nav(){const p=await me(),r=p?.role,hd=$('header .wrap');
 const L=(href,t)=>hd.append(h('a',{href,textContent:t}));
 hd.append(h('a',{href:'/',className:'logo'},h('img',{src:'/assets/img/logo.jpg',alt:'Udyamita, The Entrepreneurship Cell'})));L('/','Home');L('/events.html','Events');L('/join.html','Join us');
 if(['member','head','core','editor'].includes(r))L('/dashboard/','Dashboard');
 if(['core','editor'].includes(r))L('/studio/','Studio');
 if(r==='core')L('/admin/','Admin');
 if(p){const b=h('button',{className:'alt',textContent:'Log out',onclick:async()=>{await sb.auth.signOut();location.href='/'}});b.style.color='#fff';hd.append(b)}
 else L('/login.html','Log in')}
