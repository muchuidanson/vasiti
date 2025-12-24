import React, { useState, useEffect, useRef } from 'react';
import { ArrowRight, Fingerprint, Mail, Lock, Eye, EyeOff, Search, Menu, ShoppingBag, Bell, Filter, SlidersHorizontal, Settings, ChevronLeft, MapPin, Calendar, Ticket, MoreVertical, Plus, Edit2, CheckCircle2, X, Share2, User, AtSign, Image, Video, Camera } from 'lucide-react';
import { ScreenName } from './types';
import { USERS, POSTS, PRODUCTS, EVENTS, CHATS, NOTIFICATIONS } from './constants';
import { BottomNav, Header, SectionHeader, GradientButton } from './components/Layout';
import { StoryBubble, PostCard } from './components/Feed';
import { ProductCard, ServiceCard, EventCard } from './components/Marketplace';
import { generateCaption, askAssistant } from './services/geminiService';

const Onboarding = ({ onFinish }: { onFinish: () => void }) => {
  const [step, setStep] = useState(0);
  const steps = [
    { title: "Connect & Inspire", subtitle: "Join the most vibrant community of students.", img: "https://picsum.photos/seed/onb1/600/900" },
    { title: "Discover Your Community", subtitle: "Connect with students, vendors, and friends on campus.", img: "https://picsum.photos/seed/onb2/600/900" },
    { title: "Your Campus, Amplified", subtitle: "Buy and sell, and discover events happening right now.", img: "https://picsum.photos/seed/onb3/600/900" },
  ];

  const handleNext = () => {
    if (step < steps.length - 1) setStep(step + 1);
    else onFinish();
  };

  return (
    <div className="h-screen w-full relative bg-white flex flex-col">
      <div className="absolute top-4 right-4 z-20">
        <button onClick={onFinish} className="text-gray-500 font-medium">Skip</button>
      </div>
      <div className="flex-1 relative overflow-hidden m-4 rounded-[40px] shadow-2xl">
        <img src={steps[step].img} alt="Onboarding" className="w-full h-full object-cover" />
        <div className="absolute inset-0 bg-gradient-to-t from-black/40 to-transparent" />
      </div>
      <div className="px-8 pt-8 pb-10 flex flex-col items-center text-center">
        <h1 className="text-3xl font-light text-gray-900 mb-2">
          {steps[step].title.split(' ')[0]} <span className="font-semibold text-orange-500">&</span> {steps[step].title.split(' ').slice(2).join(' ')}
        </h1>
        {step === 2 && <h1 className="text-3xl font-medium text-orange-500 -mt-2 mb-2">Amplified</h1>}
        
        <p className="text-gray-500 mb-8 max-w-xs leading-relaxed">{steps[step].subtitle}</p>
        
        <div className="flex space-x-2 mb-8">
          {steps.map((_, i) => (
            <div key={i} className={`h-2 rounded-full transition-all duration-300 ${i === step ? 'w-8 bg-orange-500' : 'w-2 bg-gray-200'}`} />
          ))}
        </div>

        <GradientButton onClick={handleNext} className="w-full max-w-xs">
          {step === 2 ? 'Get Started' : 'Next'} <ArrowRight size={20} />
        </GradientButton>
      </div>
    </div>
  );
};

const Login = ({ onLogin }: { onLogin: () => void }) => {
  const [showPass, setShowPass] = useState(false);
  return (
    <div className="min-h-screen bg-white px-8 flex flex-col justify-center items-center">
      <h1 className="text-5xl font-light tracking-tighter mb-2 text-center uppercase">Vasiti</h1>
      <p className="text-gray-400 mb-12">The Gallery for the Culture.</p>

      <div className="w-full space-y-4 mb-8">
        <div>
          <label className="text-xs font-bold text-gray-400 tracking-wider uppercase mb-1 block">University Email</label>
          <div className="relative">
            <Mail className="absolute left-4 top-4 text-gray-400" size={20} />
            <input type="email" placeholder="student@university.edu" className="w-full bg-gray-50 rounded-xl py-4 pl-12 pr-4 outline-none focus:ring-2 focus:ring-orange-100 transition-all" />
            <span className="absolute right-4 top-4 text-gray-400">@</span>
          </div>
        </div>
        <div>
          <label className="text-xs font-bold text-gray-400 tracking-wider uppercase mb-1 block">Password</label>
          <div className="relative">
            <Lock className="absolute left-4 top-4 text-gray-400" size={20} />
            <input type={showPass ? "text" : "password"} placeholder="••••••••••••" className="w-full bg-gray-50 rounded-xl py-4 pl-12 pr-12 outline-none focus:ring-2 focus:ring-orange-100 transition-all" />
            <button onClick={() => setShowPass(!showPass)} className="absolute right-4 top-4 text-gray-400">
              {showPass ? <EyeOff size={20} /> : <Eye size={20} />}
            </button>
          </div>
        </div>
        <div className="text-right">
          <button className="text-xs text-gray-500 font-medium">Forgot Password?</button>
        </div>
      </div>

      <GradientButton onClick={onLogin} className="mb-4">
        LOG IN <ArrowRight size={20} />
      </GradientButton>
      
      <button className="w-full border border-gray-200 text-gray-900 font-semibold py-4 rounded-full mb-12">
        SIGN UP
      </button>

      <div className="relative w-full text-center border-t border-gray-100 pt-8">
        <span className="absolute -top-3 left-1/2 -translate-x-1/2 bg-white px-4 text-xs text-gray-400 uppercase tracking-widest">Or continue with</span>
        <div className="flex justify-center space-x-6">
          <button className="w-14 h-14 rounded-full bg-gray-50 flex items-center justify-center text-gray-600">
             <Fingerprint size={28} />
          </button>
        </div>
      </div>
    </div>
  );
};

export default function App() {
  const [screen, setScreen] = useState<ScreenName>(ScreenName.ONBOARDING);
  const [isComposeOpen, setIsComposeOpen] = useState(false);
  const [selectedEvent, setSelectedEvent] = useState(EVENTS[0]);
  
  // New Post State
  const [postText, setPostText] = useState('');
  const [isGenerating, setIsGenerating] = useState(false);

  const handleCompose = () => setIsComposeOpen(true);
  
  const handleGenerateCaption = async () => {
    setIsGenerating(true);
    const caption = await generateCaption(postText || 'campus life and friends');
    setPostText(caption);
    setIsGenerating(false);
  };

  const renderScreen = () => {
    switch(screen) {
      case ScreenName.ONBOARDING:
        return <Onboarding onFinish={() => setScreen(ScreenName.LOGIN)} />;
      case ScreenName.LOGIN:
        return <Login onLogin={() => setScreen(ScreenName.HOME)} />;
      case ScreenName.HOME:
        return (
          <div className="pb-24 pt-20">
            <Header title="VASITI" rightIcon={<div className="relative"><Bell size={24} /><span className="absolute top-0 right-0 w-2 h-2 bg-orange-500 rounded-full border border-white"></span></div>} />
            <div className="px-5 overflow-x-auto no-scrollbar flex mb-6">
              <StoryBubble user={USERS.current} isMe />
              {Object.values(USERS).filter(u => u.id !== 'u1').map(u => <StoryBubble key={u.id} user={u} />)}
            </div>
            {POSTS.map(post => <PostCard key={post.id} post={post} />)}
          </div>
        );
      case ScreenName.SHOP:
        return (
          <div className="pb-24 pt-4">
             <Header 
              leftIcon={<Menu size={24} />} 
              title="VASITI" 
              rightIcon={<div className="relative"><ShoppingBag size={24} /><span className="absolute -top-1 -right-1 bg-orange-500 text-white text-[10px] w-4 h-4 flex items-center justify-center rounded-full">2</span></div>} 
            />
            <div className="px-5 mt-16">
              <div className="relative mb-6">
                <Search className="absolute left-4 top-3.5 text-gray-400" size={20} />
                <input type="text" placeholder="Search textbooks, tech, services..." className="w-full bg-gray-50 rounded-xl py-3 pl-12 pr-4 outline-none text-sm" />
              </div>
              
              <div className="flex space-x-2 mb-8 overflow-x-auto no-scrollbar">
                {['All', 'Books', 'Tech', 'Services'].map((cat, i) => (
                  <button key={cat} className={`px-6 py-2 rounded-full text-sm font-medium whitespace-nowrap ${i === 0 ? 'bg-black text-white' : 'bg-gray-100 text-gray-600'}`}>{cat}</button>
                ))}
              </div>

              <SectionHeader title="Popular Items" action="See All" />
              <div className="grid grid-cols-2 gap-4 mb-8">
                {PRODUCTS.filter(p => p.type === 'ITEM').map(p => <ProductCard key={p.id} product={p} />)}
              </div>

              <SectionHeader title="Student Services" action="See All" />
              <div className="mb-8">
                {PRODUCTS.filter(p => p.type === 'SERVICE').map(p => <ServiceCard key={p.id} service={p} />)}
              </div>
              
              <SectionHeader title="Upcoming Events" action="See All" />
               <div className="mb-8">
                {EVENTS.map(e => <EventCard key={e.id} event={e} onClick={() => { setSelectedEvent(e); setScreen(ScreenName.EVENT_DETAIL); }} />)}
              </div>
            </div>
          </div>
        );
      case ScreenName.CHAT_LIST:
        return (
          <div className="pb-24 pt-20">
            <Header title="CHATS" rightIcon={<Edit2 size={24} />} />
             <div className="px-5 mb-6">
                <div className="bg-gray-50 rounded-xl flex items-center px-4 py-3">
                   <Search size={20} className="text-gray-400 mr-2" />
                   <input type="text" placeholder="Search conversations..." className="bg-transparent outline-none w-full" />
                </div>
             </div>
             <div className="px-5 flex space-x-4 overflow-x-auto no-scrollbar mb-6">
               <div className="flex flex-col items-center space-y-1">
                 <div className="w-16 h-16 rounded-full border-2 border-dashed border-gray-300 flex items-center justify-center relative">
                   <div className="w-14 h-14 bg-orange-100 rounded-full flex items-center justify-center"><MoreVertical className="text-orange-500 opacity-50" /></div>
                   <div className="absolute bottom-0 right-0 bg-orange-500 text-white rounded-full p-1"><Plus size={12} /></div>
                 </div>
                 <span className="text-xs font-medium">My Note</span>
               </div>
               {Object.values(USERS).slice(1, 4).map(u => (
                  <div key={u.id} className="flex flex-col items-center space-y-1">
                    <div className="relative">
                      <img src={u.avatar} className="w-16 h-16 rounded-full border-2 border-orange-500 p-0.5" />
                      <div className="absolute bottom-1 right-0 w-3 h-3 bg-green-500 rounded-full border border-white"></div>
                    </div>
                    <span className="text-xs font-medium">{u.name.split(' ')[0]}</span>
                  </div>
               ))}
             </div>

             <div className="px-5 space-y-6">
                {CHATS.map(chat => (
                  <div key={chat.id} className="flex items-center space-x-4">
                    <div className="relative">
                       <img src={chat.user.avatar} className="w-14 h-14 rounded-full object-cover" />
                       {chat.unreadCount && <div className="absolute -top-1 -right-1 bg-orange-500 text-white text-xs w-5 h-5 flex items-center justify-center rounded-full border-2 border-white">{chat.unreadCount}</div>}
                    </div>
                    <div className="flex-1 border-b border-gray-50 pb-4">
                      <div className="flex justify-between items-baseline mb-1">
                        <h3 className="font-bold text-gray-900">{chat.user.name}</h3>
                        <span className={`text-xs ${chat.unreadCount ? 'text-orange-500 font-bold' : 'text-gray-400'}`}>{chat.time}</span>
                      </div>
                      <p className={`text-sm line-clamp-1 ${chat.unreadCount ? 'text-gray-900 font-medium' : 'text-gray-500'}`}>{chat.lastMessage}</p>
                    </div>
                  </div>
                ))}
             </div>
          </div>
        );
      case ScreenName.PROFILE:
        return (
          <div className="pb-24 pt-4">
            <Header leftIcon={<ChevronLeft />} title="VASITI" rightIcon={<Settings />} onLeftClick={() => setScreen(ScreenName.HOME)} onRightClick={() => setScreen(ScreenName.SETTINGS)} />
            <div className="flex flex-col items-center mt-12 px-6 text-center">
              <div className="relative mb-4">
                <img src={USERS.current.avatar} className="w-28 h-28 rounded-[30px] object-cover shadow-xl" />
                <div className="absolute -bottom-2 -right-2 bg-white p-1.5 rounded-full shadow-sm">
                   <CheckCircle2 size={20} className="text-orange-500 fill-orange-500 text-white" />
                </div>
              </div>
              <h2 className="text-2xl font-medium text-gray-900 mb-1">{USERS.current.name}</h2>
              <p className="text-sm text-gray-400 mb-6">{USERS.current.university}</p>
              
              <div className="flex items-center justify-center space-x-8 w-full border-b border-gray-100 pb-8 mb-6">
                 <div className="flex flex-col">
                   <span className="text-xl font-bold text-gray-900">{USERS.current.stats?.posts}</span>
                   <span className="text-[10px] font-bold text-gray-400 tracking-widest uppercase">Posts</span>
                 </div>
                 <div className="w-px h-8 bg-gray-200"></div>
                 <div className="flex flex-col">
                   <span className="text-xl font-bold text-gray-900">{USERS.current.stats?.friends}</span>
                   <span className="text-[10px] font-bold text-gray-400 tracking-widest uppercase">Friends</span>
                 </div>
                 <div className="w-px h-8 bg-gray-200"></div>
                 <div className="flex flex-col">
                   <span className="text-xl font-bold text-gray-900">{USERS.current.stats?.following}</span>
                   <span className="text-[10px] font-bold text-gray-400 tracking-widest uppercase">Following</span>
                 </div>
              </div>

              <div className="flex space-x-3 w-full mb-8">
                <GradientButton className="flex-1 py-3 text-sm">EDIT PROFILE</GradientButton>
                <button className="flex-1 bg-gray-100 text-gray-600 font-semibold py-3 rounded-full text-sm">SHARE</button>
              </div>
              
              <div className="flex w-full border-b border-gray-200 mb-6">
                 <button className="flex-1 pb-3 border-b-2 border-orange-500 font-bold text-sm">My Posts</button>
                 <button className="flex-1 pb-3 text-gray-400 font-medium text-sm">Friends</button>
                 <button className="flex-1 pb-3 text-gray-400 font-medium text-sm">About</button>
              </div>

              <div className="grid grid-cols-2 gap-4 w-full">
                {POSTS.map(p => (
                  <div key={p.id} className="aspect-[4/5] rounded-2xl overflow-hidden bg-gray-100">
                    <img src={p.image} className="w-full h-full object-cover" />
                  </div>
                ))}
                 <div className="aspect-[4/5] rounded-2xl overflow-hidden bg-gray-100">
                    <img src="https://picsum.photos/seed/extra/400/500" className="w-full h-full object-cover" />
                  </div>
                   <div className="aspect-[4/5] rounded-2xl overflow-hidden bg-gray-100">
                    <img src="https://picsum.photos/seed/extra2/400/500" className="w-full h-full object-cover" />
                  </div>
              </div>
            </div>
          </div>
        );
      case ScreenName.EVENT_DETAIL:
        return (
          <div className="h-screen bg-white overflow-y-auto pb-24 no-scrollbar">
             <div className="relative h-72">
               <img src={selectedEvent.image} className="w-full h-full object-cover" />
               <div className="absolute inset-0 bg-black/20" />
               <Header transparent leftIcon={<div className="bg-white/20 backdrop-blur p-2 rounded-full"><ChevronLeft className="text-white" /></div>} onLeftClick={() => setScreen(ScreenName.SHOP)} rightIcon={<div className="bg-white/20 backdrop-blur p-2 rounded-full"><Share2 className="text-white" /></div>} />
               <div className="absolute bottom-4 left-5">
                  <span className="bg-orange-500 text-white text-[10px] font-bold px-2 py-1 rounded mb-2 inline-block uppercase tracking-wider">{selectedEvent.category}</span>
                  <h1 className="text-3xl font-light text-white leading-tight">{selectedEvent.title}</h1>
                  <h1 className="text-3xl font-bold text-orange-500">2024</h1>
               </div>
             </div>
             
             <div className="px-5 py-6">
               <div className="flex items-center justify-between mb-8">
                 <div className="flex -space-x-2">
                    {selectedEvent.attendees.map((u,i) => <img key={i} src={u.avatar} className="w-10 h-10 rounded-full border-2 border-white" />)}
                    <div className="w-10 h-10 rounded-full bg-black text-white flex items-center justify-center text-xs font-bold border-2 border-white">+24</div>
                 </div>
                 <div className="text-right">
                    <span className="block text-xs font-bold text-gray-900">Going with friends</span>
                    <span className="block text-xs text-gray-500">Join the vibe</span>
                 </div>
               </div>

               <div className="space-y-6 mb-8">
                 <div className="flex items-start space-x-4">
                   <div className="w-12 h-12 rounded-full bg-orange-50 flex items-center justify-center text-orange-500"><Calendar size={20} /></div>
                   <div>
                     <h3 className="font-bold text-gray-900">{selectedEvent.date}</h3>
                     <p className="text-sm text-gray-500">{selectedEvent.time || 'All Day'}</p>
                     <button className="text-orange-500 text-xs font-bold mt-1">Add to Calendar</button>
                   </div>
                 </div>
                 <div className="flex items-start space-x-4">
                   <div className="w-12 h-12 rounded-full bg-orange-50 flex items-center justify-center text-orange-500"><MapPin size={20} /></div>
                   <div>
                     <h3 className="font-bold text-gray-900">{selectedEvent.location}</h3>
                     <p className="text-sm text-gray-500">Plot 2 & 3, Water Corporation Dr, Lagos</p>
                   </div>
                 </div>
               </div>
               
               <div className="w-full h-32 bg-gray-100 rounded-2xl mb-8 overflow-hidden relative">
                  {/* Mock Map */}
                  <img src="https://picsum.photos/seed/map/800/400" className="w-full h-full object-cover opacity-50 grayscale" />
                  <div className="absolute inset-0 flex items-center justify-center">
                    <button className="bg-white px-4 py-2 rounded-full shadow-lg text-xs font-bold flex items-center gap-1"><MapPin size={12} className="text-orange-500" /> Get Directions</button>
                  </div>
               </div>

               <h3 className="text-xl font-bold mb-3">About Event</h3>
               <p className="text-gray-600 text-sm leading-relaxed mb-1 text-justify">
                 {selectedEvent.description || "Experience the ultimate fusion of art, music, and technology. We are bringing together the most vibrant minds and sounds from across the continent."}
                 <span className="text-orange-500 font-bold ml-1">Read More</span>
               </p>
             </div>

             <div className="fixed bottom-0 left-0 right-0 p-5 bg-white border-t border-gray-100 flex items-center justify-between z-50">
               <div>
                 <span className="block text-[10px] font-bold text-gray-400 uppercase">Total Price</span>
                 <span className="block text-2xl font-black text-gray-900">${selectedEvent.price?.toFixed(2) || 'FREE'}</span>
               </div>
               <GradientButton className="w-48 py-3 text-sm shadow-orange-500/40">
                 Get Tickets <Ticket size={18} />
               </GradientButton>
             </div>
          </div>
        );
      case ScreenName.SETTINGS:
        return (
          <div className="pb-24 pt-4 bg-white min-h-screen">
             <Header leftIcon={<ChevronLeft />} title="Settings & Privacy" onLeftClick={() => setScreen(ScreenName.PROFILE)} />
             <div className="mt-16 px-6">
                <SectionHeader title="Account" />
                <div className="space-y-6 mb-8">
                   {['Edit Profile', 'Change Password', 'Payment Methods'].map(item => (
                     <div key={item} className="flex justify-between items-center text-gray-900 font-medium">
                        <div className="flex items-center gap-4">
                           <div className="w-10 h-10 rounded-xl bg-gray-50 flex items-center justify-center text-gray-900">
                             {item.includes('Profile') ? <User size={18} /> : item.includes('Password') ? <Lock size={18} /> : <ShoppingBag size={18} />}
                           </div>
                           {item}
                        </div>
                        <ChevronLeft className="rotate-180 text-gray-300" size={20} />
                     </div>
                   ))}
                </div>

                <SectionHeader title="Notifications" />
                 <div className="space-y-6 mb-8">
                   <div className="flex justify-between items-center">
                     <div className="flex items-center gap-4">
                        <div className="w-10 h-10 rounded-xl bg-gray-50 flex items-center justify-center text-gray-900"><Bell size={18} /></div>
                        <span className="font-medium">Push Notifications</span>
                     </div>
                     <div className="w-12 h-6 bg-orange-500 rounded-full relative"><div className="w-5 h-5 bg-white rounded-full absolute top-0.5 right-0.5"></div></div>
                   </div>
                    <div className="flex justify-between items-center">
                     <div className="flex items-center gap-4">
                        <div className="w-10 h-10 rounded-xl bg-gray-50 flex items-center justify-center text-gray-900"><Mail size={18} /></div>
                        <span className="font-medium">Email Updates</span>
                     </div>
                     <div className="w-12 h-6 bg-gray-200 rounded-full relative"><div className="w-5 h-5 bg-white rounded-full absolute top-0.5 left-0.5"></div></div>
                   </div>
                 </div>

                 <div className="text-center mt-12">
                   <button onClick={() => setScreen(ScreenName.LOGIN)} className="text-orange-500 font-bold">Log Out</button>
                   <p className="text-xs text-gray-400 mt-4">Vasiti v2.4.0</p>
                 </div>
             </div>
          </div>
        )
      default:
        return null;
    }
  }

  return (
    <div className="max-w-md mx-auto min-h-screen bg-gray-50 shadow-2xl overflow-hidden relative font-sans">
      {renderScreen()}
      
      {/* Compose Modal */}
      {isComposeOpen && (
        <div className="fixed inset-0 z-[60] bg-black/50 backdrop-blur-sm flex items-end sm:items-center justify-center">
          <div className="bg-white w-full sm:w-[90%] sm:rounded-3xl rounded-t-3xl p-6 shadow-2xl animate-slide-up relative">
             <div className="flex justify-between items-center mb-6">
               <button onClick={() => setIsComposeOpen(false)} className="text-gray-500 font-medium">Cancel</button>
               <h3 className="font-bold text-lg">New Post</h3>
               <div className="w-8 h-8 rounded-full overflow-hidden"><img src={USERS.current.avatar} className="w-full h-full" /></div>
             </div>
             
             <textarea 
               value={postText}
               onChange={(e) => setPostText(e.target.value)}
               placeholder="Share your story..." 
               className="w-full h-32 text-lg outline-none resize-none placeholder:text-gray-300 mb-4"
             />

             {/* Gemini Integration */}
             <div className="flex justify-end mb-4">
               <button 
                  onClick={handleGenerateCaption}
                  disabled={isGenerating}
                  className="bg-purple-50 text-purple-600 px-3 py-1.5 rounded-lg text-xs font-bold flex items-center gap-1 hover:bg-purple-100 transition-colors"
                >
                  {isGenerating ? '✨ Thinking...' : '✨ Magic Caption'}
               </button>
             </div>
             
             <div className="flex space-x-3 mb-8">
               <button className="flex items-center space-x-1 px-4 py-2 bg-gray-50 rounded-full text-xs font-bold text-gray-600">
                 <MapPin size={14} className="text-orange-500" /> <span>Add Location</span>
               </button>
                <button className="flex items-center space-x-1 px-4 py-2 bg-gray-50 rounded-full text-xs font-bold text-gray-600">
                 <AtSign size={14} className="text-orange-500" /> <span>Tag Friends</span>
               </button>
             </div>

             <div className="border-t border-gray-100 pt-4 flex justify-between items-center">
                <div className="flex space-x-6 text-gray-400">
                   <Image size={24} />
                   <Video size={24} />
                   <Camera size={24} />
                </div>
                <GradientButton onClick={() => { setIsComposeOpen(false); setPostText(''); }} className="px-8 py-2 w-auto text-sm" fullWidth={false}>Post</GradientButton>
             </div>
          </div>
        </div>
      )}

      {/* Conditionally render Bottom Nav */}
      {[ScreenName.HOME, ScreenName.SHOP, ScreenName.CHAT_LIST, ScreenName.PROFILE].includes(screen) && (
        <BottomNav currentScreen={screen} onNavigate={setScreen} onCompose={handleCompose} />
      )}
    </div>
  );
}