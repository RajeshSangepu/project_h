import { supabase } from './supabase';

export async function getProfile(userId) {
  const { data, error } = await supabase.from('profiles').select('*').eq('id', userId).single();
  if (error) throw error;
  return data;
}
export async function getHostels({ ownerId, includePending = false } = {}) {
  let q = supabase.from('hostels').select('*, hostel_images(image_url,sort_order), room_types(*)').order('created_at', { ascending: false });
  if (ownerId) q = q.eq('owner_id', ownerId);
  else if (!includePending) q = q.eq('verification_status', 'approved').eq('is_active', true);
  const { data, error } = await q;
  if (error) throw error;
  return data || [];
}
export async function saveHostel(input, ownerId, existingId) {
  const payload = {
    owner_id: ownerId, name: input.name.trim(), description: input.description || '', city: 'Hyderabad',
    area: input.area.trim(), address: input.address || '', gender_category: input.gender_category,
    monthly_rent: Number(input.monthly_rent), security_deposit: Number(input.security_deposit || 0), sharing_type: input.sharing_type || 'Double',
    food_available: !!input.food_available, ac_available: !!input.ac_available,
    amenities: input.amenities || [], rules: input.rules || '', contact_phone: input.contact_phone || '',
    available_beds: Number(input.available_beds || 0), is_active: true
  };
  let result;
  if (existingId) result = await supabase.from('hostels').update(payload).eq('id', existingId).select().single();
  else result = await supabase.from('hostels').insert(payload).select().single();
  if (result.error) throw result.error;
  return result.data;
}
export async function sendEnquiry(table, values) {
  const { data, error } = await supabase.from(table).insert(values).select().single();
  if (error) throw error;
  return data;
}
export async function getMyRequests(userId, role) {
  let q = supabase.from('visit_requests').select('*, hostels(name,area,owner_id), profiles:profiles!visit_requests_seeker_id_fkey(full_name,phone)').order('created_at',{ascending:false});
  if (role === 'seeker') q = q.eq('seeker_id', userId);
  const { data, error } = await q;
  if (error) throw error;
  return data || [];
}
export async function getAdminHostels() {
  const { data, error } = await supabase.from('hostels').select('*, profiles:profiles!hostels_owner_id_fkey(full_name,phone)').order('created_at',{ascending:false});
  if (error) throw error;
  return data || [];
}
export async function updateVerification(id, status) {
  const { error } = await supabase.from('hostels').update({ verification_status: status }).eq('id', id);
  if (error) throw error;
}
export async function getWishlist(userId) {
  const { data, error } = await supabase.from('wishlists').select('hostel_id').eq('seeker_id',userId);
  if (error) throw error;
  return (data || []).map(x => x.hostel_id);
}
export async function setWishlist(userId, hostelId, saved) {
  const q = saved
    ? supabase.from('wishlists').insert({ seeker_id:userId, hostel_id:hostelId })
    : supabase.from('wishlists').delete().eq('seeker_id',userId).eq('hostel_id',hostelId);
  const { error } = await q;
  if (error) throw error;
}

export async function uploadHostelPhotos(files, ownerId, hostelId) {
  const urls = [];
  for (const file of files) {
    if (!['image/jpeg','image/png','image/webp'].includes(file.type)) throw new Error('Use JPG, PNG or WebP images.');
    if (file.size > 5 * 1024 * 1024) throw new Error('Each photo must be 5 MB or smaller.');
    const safeName = file.name.toLowerCase().replace(/[^a-z0-9._-]/g,'-');
    const path = `${ownerId}/${hostelId}/${crypto.randomUUID()}-${safeName}`;
    const { error: uploadError } = await supabase.storage.from('hostel-photos').upload(path,file,{upsert:false,contentType:file.type});
    if (uploadError) throw uploadError;
    const { data } = supabase.storage.from('hostel-photos').getPublicUrl(path);
    urls.push(data.publicUrl);
  }
  if (urls.length) {
    const rows = urls.map((image_url,sort_order)=>({hostel_id:hostelId,image_url,sort_order}));
    const { error } = await supabase.from('hostel_images').insert(rows);
    if (error) throw error;
  }
  return urls;
}

export async function getMyBookings(userId, role) {
  let q = supabase.from('booking_requests').select('*, hostels(name,area), profiles:profiles!booking_requests_seeker_id_fkey(full_name,phone)').order('created_at',{ascending:false});
  if (role === 'seeker') q = q.eq('seeker_id', userId);
  const { data, error } = await q;
  if (error) throw error;
  return data || [];
}
