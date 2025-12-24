import React from 'react';
import { Star, MapPin, Users } from 'lucide-react';
import { Product, Event } from '../types';

export const ProductCard: React.FC<{ product: Product; onClick?: () => void }> = ({ product, onClick }) => (
  <div onClick={onClick} className="bg-white rounded-2xl overflow-hidden shadow-sm border border-gray-100 flex flex-col h-full">
    <div className="relative aspect-square">
      <img src={product.image} alt={product.title} className="w-full h-full object-cover" />
      <div className="absolute top-3 right-3 bg-white/90 backdrop-blur px-2 py-1 rounded-lg text-sm font-bold text-gray-900 shadow-sm">
        ${product.price}
      </div>
    </div>
    <div className="p-3 flex-1 flex flex-col">
      <h3 className="font-bold text-gray-900 text-sm mb-1 line-clamp-2 leading-tight">{product.title}</h3>
      <div className="mt-auto flex items-center justify-between">
        <div className="flex items-center space-x-2">
          <img src={product.seller.avatar} alt="seller" className="w-5 h-5 rounded-full" />
          <span className="text-xs text-gray-500 truncate max-w-[80px]">{product.seller.name.split(' ')[0]}</span>
        </div>
        {product.rating && (
          <div className="flex items-center text-xs font-bold text-orange-500">
            <Star size={10} fill="currentColor" className="mr-0.5" />
            {product.rating}
          </div>
        )}
      </div>
    </div>
  </div>
);

export const ServiceCard: React.FC<{ service: Product }> = ({ service }) => (
  <div className="flex bg-white p-3 rounded-2xl shadow-sm border border-gray-100 items-center space-x-4 mb-3">
    <img src={service.image} alt={service.title} className="w-20 h-20 rounded-xl object-cover" />
    <div className="flex-1">
      <div className="flex justify-between items-start">
        <h3 className="font-bold text-gray-900 text-sm">{service.title}</h3>
        <span className="text-orange-500 font-bold text-sm">${service.price}{service.type === 'SERVICE' ? '/hr' : ''}+</span>
      </div>
      <p className="text-xs text-gray-500 mt-1 line-clamp-2">{service.description || "Top rated service on campus. Available weekends."}</p>
      <div className="flex items-center mt-2 text-xs text-gray-600">
        <Star size={12} className="text-yellow-400 fill-current mr-1" />
        <span className="font-bold mr-1">{service.rating}</span>
        <span className="text-gray-400">• {service.reviews} reviews</span>
      </div>
    </div>
  </div>
);

export const EventCard: React.FC<{ event: Event; variant?: 'trending' | 'upcoming'; onClick?: () => void }> = ({ event, variant = 'upcoming', onClick }) => {
  if (variant === 'trending') {
    return (
      <div onClick={onClick} className="relative w-64 flex-shrink-0 rounded-3xl overflow-hidden aspect-[4/5] mr-4">
        <img src={event.image} alt={event.title} className="absolute inset-0 w-full h-full object-cover" />
        <div className="absolute inset-0 bg-gradient-to-t from-black/80 via-transparent to-transparent" />
        <div className="absolute bottom-4 left-4 right-4">
          <span className="inline-block bg-white/20 backdrop-blur border border-white/30 text-white text-[10px] font-bold px-2 py-1 rounded-md uppercase mb-2">
            {event.category}
          </span>
          <h3 className="text-white font-bold text-lg leading-tight">{event.title}</h3>
          <div className="flex items-center text-white/80 text-xs mt-1">
            <Users size={12} className="mr-1" /> 2.4k interested
          </div>
        </div>
      </div>
    );
  }

  return (
    <div onClick={onClick} className="flex bg-white rounded-2xl p-3 shadow-sm border border-gray-100 mb-4 items-center">
      <div className="w-20 h-20 flex-shrink-0 bg-orange-100 rounded-xl flex flex-col items-center justify-center mr-4 text-orange-600">
        <span className="text-xs font-bold uppercase">{event.date.split(' ')[0]}</span>
        <span className="text-2xl font-black">{event.date.split(' ')[1]}</span>
      </div>
      <div className="flex-1">
        <h3 className="font-bold text-gray-900 text-base">{event.title}</h3>
        <div className="flex items-center text-gray-500 text-xs mt-1 mb-2">
          <MapPin size={12} className="mr-1" />
          {event.location}
        </div>
        <div className="flex -space-x-2">
          {event.attendees.map((u, i) => (
            <img key={i} src={u.avatar} className="w-6 h-6 rounded-full border-2 border-white" alt={u.name} />
          ))}
          <div className="w-6 h-6 rounded-full bg-gray-100 border-2 border-white flex items-center justify-center text-[8px] font-bold text-gray-500">
            +18
          </div>
        </div>
      </div>
      <img src={event.image} className="w-16 h-24 object-cover rounded-lg ml-2 hidden sm:block" alt="" />
    </div>
  );
};
