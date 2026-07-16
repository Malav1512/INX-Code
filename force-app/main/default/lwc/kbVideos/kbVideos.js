import { LightningElement, api, track } from 'lwc';
import { resolveFeatureIconUrl } from 'c/featureIcons';

export default class KbVideos extends LightningElement {
    @api categories = [];
    @api articles = [];
    @api paneTitle;
    @api paneDescription;

    get displayTitle() {
        return this.paneTitle || 'Videos';
    }

    get displayDescription() {
        return this.paneDescription !== undefined ? this.paneDescription : 'A collection of videos ranging from Best Enrollment Practices for Invixium devices to tutorial videos for IXM Devices and IXM WEB. New videos will be added periodically. If you have specific requests, please contact our support team.';
    }

    @track searchTerm = '';
    @track searchKey = '';
    @track expandedSections = {};
    
    @track isVideoModalOpen = false;
    @track currentVideoUrl = '';

    // Sub-videos details view states
    @track isDetailsView = false;
    @track selectedArticleTitle = '';
    @track selectedArticleSubtitle = '';
    @track detailVideos = [];

    delayTimeout;

    get filteredVideosList() {
        const query = this.searchKey.toLowerCase();

        // Group articles by parent category lookup Id
        const subcategoriesByCategory = {};
        const directVideosByCategory = {};

        this.articles.forEach(art => {
            const matchesQuery = !query || 
                (art.Title__c && art.Title__c.toLowerCase().includes(query)) ||
                (art.Subtitle__c && art.Subtitle__c.toLowerCase().includes(query)) ||
                (art.Search_Keywords__c && art.Search_Keywords__c.toLowerCase().includes(query));

            if (!matchesQuery) return;

            // Resolve parent category ID and subcategory status
            let parentCatId = art.Category__c || 'unassigned';
            let isSubcategory = false;
            const cat = this.categories.find(c => c.Id === art.Category__c);
            if (cat && cat.Parent_Category__c) {
                parentCatId = cat.Parent_Category__c;
                isSubcategory = true;
            }

            let formattedDate = '';
            if (art.Release_Date__c) {
                formattedDate = art.Release_Date__c;
            } else if (art.LastModifiedDate) {
                formattedDate = new Date(art.LastModifiedDate).toLocaleDateString('en-US', {
                    year: 'numeric',
                    month: 'short',
                    day: 'numeric'
                });
            }

            if (isSubcategory) {
                // Group under subcategories (subcategory cards flow)
                if (!subcategoriesByCategory[parentCatId]) {
                    subcategoriesByCategory[parentCatId] = [];
                }

                // Count videos in the article
                let videoCount = 0;
                if (art.Additional_Files__c) {
                    try {
                        const parsed = JSON.parse(art.Additional_Files__c);
                        videoCount = parsed.length;
                    } catch (e) {
                        videoCount = 0;
                    }
                } else if (art.Video_URL__c) {
                    videoCount = 1;
                }

                subcategoriesByCategory[parentCatId].push({
                    id: art.Id,
                    title: art.Title__c || 'Untitled Video Folder',
                    date: formattedDate,
                    iconUrl: resolveFeatureIconUrl(art),
                    videoCount: videoCount,
                    videoCountText: `${videoCount} video${videoCount !== 1 ? 's' : ''}`,
                    desc: art.Subtitle__c || ''
                });
            } else {
                // Group under direct videos (earlier flow/UI)
                if (!directVideosByCategory[parentCatId]) {
                    directVideosByCategory[parentCatId] = [];
                }

                directVideosByCategory[parentCatId].push({
                    id: art.Id,
                    title: art.Title__c || 'Untitled Video',
                    date: formattedDate,
                    videoUrl: art.Video_URL__c || art.External_Link__c || '#',
                    thumbnail: art.Thumbnail_URL__c || ''
                });
            }
        });

        // Map parent categories to sections
        const parentCategories = this.categories.filter(cat => !cat.Parent_Category__c);
        const sections = parentCategories.map(cat => {
            const subcategories = subcategoriesByCategory[cat.Id] || [];
            const directVideos = directVideosByCategory[cat.Id] || [];

            if (this.expandedSections[cat.Id] === undefined) {
                this.expandedSections[cat.Id] = true; // default expand
            }

            const isOpen = this.expandedSections[cat.Id];

            return {
                id: cat.Id,
                category: cat.Name,
                subcategories: subcategories,
                hasSubcategories: subcategories.length > 0,
                videos: directVideos,
                hasVideos: directVideos.length > 0,
                hasContent: subcategories.length > 0 || directVideos.length > 0,
                isOpen: isOpen,
                chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright'
            };
        });

        // Add unassigned if any
        if (directVideosByCategory['unassigned'] || subcategoriesByCategory['unassigned']) {
            const subcategories = subcategoriesByCategory['unassigned'] || [];
            const directVideos = directVideosByCategory['unassigned'] || [];
            if (this.expandedSections['unassigned'] === undefined) {
                this.expandedSections['unassigned'] = true;
            }
            const isOpen = this.expandedSections['unassigned'];
            sections.push({
                id: 'unassigned',
                category: 'General Videos',
                subcategories: subcategories,
                hasSubcategories: subcategories.length > 0,
                videos: directVideos,
                hasVideos: directVideos.length > 0,
                hasContent: true,
                isOpen: isOpen,
                chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright'
            });
        }

        return sections.filter(sec => sec.hasContent);
    }

    get hasVideos() {
        return this.filteredVideosList.length > 0;
    }

    toggleSection(event) {
        const sectionId = event.currentTarget.dataset.section;
        this.expandedSections = {
            ...this.expandedSections,
            [sectionId]: !this.expandedSections[sectionId]
        };
    }

    handleSearchKeyChange(event) {
        this.searchTerm = event.target.value;
        window.clearTimeout(this.delayTimeout);
        this.delayTimeout = setTimeout(() => {
            this.searchKey = this.searchTerm;
        }, 300);
    }

    handleCardClick(event) {
        const artId = event.currentTarget.dataset.id;
        const art = this.articles.find(a => a.Id === artId);
        if (art) {
            this.selectedArticleTitle = art.Title__c;
            this.selectedArticleSubtitle = art.Subtitle__c || '';
            const videos = [];
            
            if (art.Additional_Files__c) {
                try {
                    const parsed = JSON.parse(art.Additional_Files__c);
                    parsed.forEach((vid, index) => {
                        videos.push({
                            id: vid.id || `vid-${index}`,
                            title: vid.title || 'Untitled Video',
                            videoUrl: vid.url,
                            date: vid.date ? this.formatDate(vid.date) : '',
                            thumbnail: vid.thumbnail || ''
                        });
                    });
                } catch (e) {
                    console.error('Error parsing Additional_Files__c for videos:', e);
                }
            }
            
            // Fallback for backwards compatibility if no additional files are added but main file/video is populated
            if (videos.length === 0 && art.Video_URL__c) {
                let formattedDate = '';
                if (art.Release_Date__c) {
                    formattedDate = art.Release_Date__c;
                } else if (art.LastModifiedDate) {
                    formattedDate = new Date(art.LastModifiedDate).toLocaleDateString('en-US', {
                        year: 'numeric',
                        month: 'short',
                        day: 'numeric'
                    });
                }
                videos.push({
                    id: 'main-video',
                    title: art.Title__c || 'Main Video',
                    videoUrl: art.Video_URL__c,
                    date: formattedDate,
                    thumbnail: art.Thumbnail_URL__c || ''
                });
            }

            this.detailVideos = videos;
            this.isDetailsView = true;
        }
    }

    handleBack() {
        this.isDetailsView = false;
        this.selectedArticleTitle = '';
        this.selectedArticleSubtitle = '';
        this.detailVideos = [];
    }

    formatDate(dateVal) {
        if (!dateVal) return '';
        const dateStr = String(dateVal).trim();
        
        // Check if already in "5 August, 2024" format (day month, year)
        if (/^\d{1,2}\s+[A-Za-z]+,\s*\d{4}$/.test(dateStr)) {
            return dateStr;
        }

        // Check if in "August 5, 2024" format and convert directly
        const usFormatRegex = /^([A-Za-z]+)\s+(\d{1,2}),\s*(\d{4})$/;
        const match = dateStr.match(usFormatRegex);
        if (match) {
            return `${match[2]} ${match[1]}, ${match[3]}`;
        }

        try {
            const d = new Date(dateStr);
            if (isNaN(d.getTime())) return dateStr;
            
            const isUtc = dateStr.includes('T') || /^\d{4}-\d{2}-\d{2}$/.test(dateStr);
            const day = isUtc ? d.getUTCDate() : d.getDate();
            const month = d.toLocaleDateString('en-US', { 
                timeZone: isUtc ? 'UTC' : undefined, 
                month: 'long' 
            });
            const year = isUtc ? d.getUTCFullYear() : d.getFullYear();
            
            return `${day} ${month}, ${year}`;
        } catch (e) {
            return dateStr;
        }
    }

    getEmbedUrl(url) {
        if (!url) return url;
        
        // Match YouTube video ID
        const youtubeRegex = /(?:youtube\.com\/(?:[^\/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?\/\s]{11})/i;
        const match = url.match(youtubeRegex);
        
        if (match && match[1]) {
            return `https://www.youtube.com/embed/${match[1]}?autoplay=1`;
        }
        
        return url;
    }

    handlePlayVideo(event) {
        const url = event.currentTarget.dataset.url;
        if (url && url !== '#') {
            this.currentVideoUrl = this.getEmbedUrl(url);
            this.isVideoModalOpen = true;
        }
    }

    closeVideoModal() {
        this.isVideoModalOpen = false;
        this.currentVideoUrl = '';
    }
}