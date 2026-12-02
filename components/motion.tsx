'use client';
import { useEffect,useRef } from 'react';
export function Motion(){const bar=useRef<HTMLDivElement>(null);useEffect(()=>{
 const reduced=window.matchMedia('(prefers-reduced-motion: reduce)');if(reduced.matches)return;
 const observer=new IntersectionObserver(entries=>{entries.forEach(entry=>{if(!entry.isIntersecting)return;entry.target.animate([{opacity:.12,transform:'translateY(24px)'},{opacity:1,transform:'translateY(0)'}],{duration:650,easing:'cubic-bezier(.16,1,.3,1)'});observer.unobserve(entry.target);});},{threshold:.12});
 document.querySelectorAll('[data-reveal]').forEach(el=>observer.observe(el));
 let frame=0;const progress=()=>{cancelAnimationFrame(frame);frame=requestAnimationFrame(()=>{const total=document.documentElement.scrollHeight-innerHeight;if(bar.current)bar.current.style.transform=`scaleX(${total>0?Math.min(1,scrollY/total):0})`;});};
 addEventListener('scroll',progress,{passive:true});progress();return()=>{observer.disconnect();removeEventListener('scroll',progress);cancelAnimationFrame(frame);};
 },[]);return <div ref={bar} className="scroll-progress" aria-hidden="true"/>;}
